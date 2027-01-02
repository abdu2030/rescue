import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'map_look.dart';

export 'map_look.dart';

/// Draws a map with MapLibre. It is the only place where the app talks to it.
///
/// It reads files of this phone only, and never asks the internet.
class RescueMapView extends StatefulWidget {
  const RescueMapView(this.look, this.follower, {super.key});

  final MapLook look;
  final MapFollower follower;

  @override
  State<RescueMapView> createState() => _RescueMapViewState();
}

class _RescueMapViewState extends State<RescueMapView> implements MapHand {
  static const _name = 'org.rescuemesh.map';

  MethodChannel? _channel;
  bool _isDrawn = false;

  /// What Android draws, with the signs as PNG in the size of this screen. Null
  /// until they are painted the first time.
  Map<String, Object>? _drawing;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_drawing == null) unawaited(_draw());
  }

  @override
  void didUpdateWidget(RescueMapView old) {
    super.didUpdateWidget(old);
    final look = widget.look;
    if (!look.hasSameStyle(old.look)) {
      unawaited(_draw());
    } else if (_isDrawn && !mapEquals(look.content, old.look.content)) {
      unawaited(_call('fill', look.content));
    }
  }

  Future<void> _draw() async {
    _isDrawn = false;
    final look = widget.look;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final drawing = {
      'style': look.style,
      'signs': {
        for (final MapEntry(key: name, value: sign) in look.signs.entries)
          name: await _pictureOf(sign, ratio),
      },
      'pressable': look.pressable,
    };
    // A later one may be under way.
    if (!mounted || !look.hasSameStyle(widget.look)) return;
    if (_drawing == null) {
      setState(() => _drawing = drawing);
    } else {
      _drawing = drawing;
      await _call('draw', drawing);
    }
  }

  static Future<Uint8List> _pictureOf(MapSign sign, double ratio) async {
    final recorder = PictureRecorder();
    sign.paint(Canvas(recorder)..scale(ratio));
    final size = sign.size * ratio;
    final picture = recorder.endRecording();
    final image = await picture.toImage(size.width.ceil(), size.height.ceil());
    final bytes = await image.toByteData(format: ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    return bytes!.buffer.asUint8List();
  }

  @override
  Widget build(BuildContext context) => switch (_drawing) {
    null => const SizedBox.expand(),
    final drawing => _view(drawing),
  };

  Widget _view(Map<String, Object> drawing) => AndroidView(
    viewType: _name,
    creationParams: {
      ...drawing,
      'camera': widget.look.start.toJson(),
      'limits': widget.look.limits.toJson(),
    },
    creationParamsCodec: const StandardMessageCodec(),
    // A page that scrolls must not take the movement away from the map.
    gestureRecognizers: const {
      Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
    },
    onPlatformViewCreated: (id) {
      _channel = MethodChannel('$_name/$id')..setMethodCallHandler(_hear);
      // Another style may have come while Android made the view.
      if (!identical(drawing, _drawing)) unawaited(_call('draw', _drawing));
      widget.follower.onReady(this);
    },
  );

  Future<void> _hear(MethodCall call) async {
    if (!mounted) return;
    final follower = widget.follower;
    switch ((call.method, call.arguments)) {
      case ('drawn', _):
        _isDrawn = true;
        // It may have changed while the map was drawn.
        await _call('fill', widget.look.content);
      case ('failed', final Object? why):
        follower.onFailed('$why');
      case ('moved', final Map<Object?, Object?> camera):
        follower.onMoved(MapCamera.fromJson(camera));
      case (
        'pressed',
        {
          'latitude': final double latitude,
          'longitude': final double longitude,
          'id': final String? id,
          'isGroup': final bool isGroup,
        },
      ):
        follower.onPressed(
          MapPress(
            latitude: latitude,
            longitude: longitude,
            id: id,
            isGroup: isGroup,
          ),
        );
    }
  }

  @override
  Future<void> moveTo(MapCamera camera) => _call('move', camera.toJson());

  Future<void> _call(String method, Object? content) async {
    try {
      await _channel?.invokeMethod<void>(method, content);
    } on PlatformException catch (error) {
      if (mounted) widget.follower.onFailed(error.message ?? error.code);
    } on MissingPluginException {
      // The map is gone already.
    }
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }
}
