import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_colors.dart';
import '../tokens/rescue_space.dart';
import '../tokens/rescue_type.dart';
import 'key_side.dart';

/// Long enough that a touch by accident does nothing.
const sosHoldTime = Duration(milliseconds: 1500);

/// How long the first tap on the field counts. A screen reader needs some
/// seconds to say what happens next.
const sosSecondTapTime = Duration(seconds: 8);

/// What the red key and the red field say.
class SosWords {
  const SosWords({
    required this.name,
    required this.action,
    required this.note,
    required this.keepHolding,
    required this.tapAgain,
    required this.tapHint,
    required this.holdHint,
  });

  final String name;

  /// How an SOS is saved.
  final String action;
  final String note;
  final String keepHolding;

  /// Replaces [action] after the first tap.
  final String tapAgain;

  /// What a tap and a long press do, for people who cannot see the screen.
  final String tapHint;
  final String holdHint;
}

/// The red key in the bottom corner. It is in the same place on every screen.
///
/// The thumb covers it, so a line above it shows that holding works.
class SosKey extends StatelessWidget {
  const SosKey(
    this.words, {
    super.key,
    required this.onTap,
    required this.onSos,
  });

  static const width = 80.0;

  final SosWords words;

  /// Shows the field, for people who cannot hold.
  final VoidCallback onTap;

  /// Saves the SOS.
  final VoidCallback onSos;

  @override
  Widget build(BuildContext context) => _Holdable(
    onTap: onTap,
    onHeld: onSos,
    tapHint: words.tapHint,
    holdHint: words.holdHint,
    builder: (context, progress) => progress == null
        ? _name(context)
        : _LineAbove(
            line: _HoldLine(words.keepHolding, progress),
            child: _name(context),
          ),
  );

  Widget _name(BuildContext context) => SafeArea(
    top: false,
    left: KeySide.isLeftOf(context),
    right: !KeySide.isLeftOf(context),
    child: Container(
      width: width,
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: RescueSpace.s),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          words.name,
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(color: RescueColors.paper),
        ),
      ),
    ),
  );
}

/// The large field that the key grows into. Holding it saves an SOS, and so do
/// two taps.
class SosField extends StatefulWidget {
  const SosField(
    this.words, {
    super.key,
    required this.onSos,
    this.needsSecondTap = true,
  });

  final SosWords words;
  final VoidCallback onSos;

  /// False when a tap on the key came before.
  final bool needsSecondTap;

  @override
  State<SosField> createState() => _SosFieldState();
}

class _SosFieldState extends State<SosField> {
  Timer? _waitingForTap;

  bool get _isTapped => _waitingForTap != null;

  @override
  void dispose() {
    _waitingForTap?.cancel();
    super.dispose();
  }

  void _tap() {
    if (_isTapped || !widget.needsSecondTap) return _save();
    setState(() => _waitingForTap = Timer(sosSecondTapTime, _forgetTap));
  }

  void _save() {
    _forgetTap();
    widget.onSos();
  }

  void _forgetTap() {
    _waitingForTap?.cancel();
    if (mounted) setState(() => _waitingForTap = null);
  }

  @override
  Widget build(BuildContext context) {
    final words = widget.words;
    final field = _Holdable(
      onTap: _tap,
      onHeld: _save,
      tapHint: words.tapHint,
      holdHint: words.holdHint,
      corners: const BorderRadius.all(RescueCorner.large),
      builder: (context, progress) => Stack(
        clipBehavior: Clip.none,
        children: [
          _words(
            context,
            action: progress != null
                ? words.keepHolding
                : _isTapped
                ? words.tapAgain
                : words.action,
          ),
          if (_isTapped)
            // Inside of the red. On its edge, nobody would see it next to a
            // white page.
            const Positioned.fill(
              child: Padding(
                padding: EdgeInsets.all(RescueSpace.xs),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.all(Radius.circular(14)),
                    border: Border.fromBorderSide(
                      BorderSide(color: RescueColors.paper, width: 3),
                    ),
                  ),
                ),
              ),
            ),
          if (progress != null)
            // Above the field, because the words fill it.
            Positioned(
              left: 0,
              right: 0,
              top: -_ProgressBar.height - RescueSpace.xs,
              child: _ProgressBar(progress, corners: RescueCorner.pressable),
            ),
        ],
      ),
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(RescueSpace.s),
        child: field,
      ),
    );
  }

  Widget _words(BuildContext context, {required String action}) {
    final text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 120),
      padding: const EdgeInsets.symmetric(
        horizontal: RescueSpace.m,
        vertical: RescueSpace.s,
      ),
      child: Row(
        spacing: RescueSpace.m,
        children: [
          Text(
            widget.words.name,
            // A sign more than a word. It cannot be missed at any size.
            textScaler: TextScaler.noScaling,
            style: text.displayLarge?.copyWith(color: RescueColors.paper),
          ),
          Expanded(
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: RescueType.maxScaleOfLargeText,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: RescueSpace.xs,
                children: [
                  Text(
                    action,
                    style: text.titleLarge?.copyWith(color: RescueColors.paper),
                  ),
                  Text(
                    widget.words.note,
                    style: const TextStyle(color: RescueColors.paper),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A red ground that knows a tap from a long hold.
///
/// It makes no sound and no vibration, because somebody may be hiding. The
/// finger may tremble, as long as it stays on the ground.
class _Holdable extends StatefulWidget {
  const _Holdable({
    required this.onTap,
    required this.onHeld,
    required this.tapHint,
    required this.holdHint,
    this.corners = BorderRadius.zero,
    required this.builder,
  });

  final VoidCallback onTap;
  final VoidCallback onHeld;
  final String tapHint;
  final String holdHint;
  final BorderRadius corners;

  /// Gets the progress from 0 to 1, or null while nobody holds.
  final Widget Function(BuildContext context, double? progress) builder;

  @override
  State<_Holdable> createState() => _HoldableState();
}

class _HoldableState extends State<_Holdable>
    with SingleTickerProviderStateMixin {
  /// A tap is shorter than this part, and shows no progress.
  static const _tapPart = 0.12;

  late final _hold = AnimationController(
    vsync: this,
    duration: sosHoldTime,
    // Phones without animations would shorten the time to almost nothing.
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_onHold);
  int? _finger;
  bool _isHeld = false;

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  void _onHold(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _isHeld = true;
    _finger = null;
    _hold.reset();
    widget.onHeld();
  }

  void _onDown(PointerDownEvent event) {
    if (_finger != null || _isHeld) return;
    _finger = event.pointer;
    _hold.forward(from: 0);
  }

  void _onMove(PointerMoveEvent event) {
    if (event.pointer != _finger) return;
    final ground = context.findRenderObject()! as RenderBox;
    if (!ground.size.contains(ground.globalToLocal(event.position))) _stop();
  }

  void _onEnd(PointerEvent event) {
    // The end of a hold is not a tap. The tap would come later in this task.
    if (_isHeld) scheduleMicrotask(() => _isHeld = false);
    if (event.pointer == _finger) _stop();
  }

  void _stop() {
    _finger = null;
    _hold.reset();
  }

  void _onTap() {
    if (!_isHeld) widget.onTap();
  }

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      liveRegion: true,
      onTapHint: widget.tapHint,
      onLongPressHint: widget.holdHint,
      onLongPress: widget.onHeld,
      child: Listener(
        onPointerDown: _onDown,
        onPointerMove: _onMove,
        onPointerUp: _onEnd,
        onPointerCancel: _onEnd,
        child: AnimatedBuilder(
          animation: _hold,
          builder: (context, _) => Material(
            color: _hold.value == 0 ? RescueColors.red : RescueColors.redHeld,
            borderRadius: widget.corners,
            child: InkWell(
              enableFeedback: false,
              // The ground itself answers the finger. The usual effect would
              // make it pale.
              splashFactory: NoSplash.splashFactory,
              highlightColor: Colors.transparent,
              onTap: _onTap,
              child: widget.builder(
                context,
                _hold.value < _tapPart ? null : _hold.value,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Shows [line] directly above [child], over the whole width of the screen.
///
/// Only while somebody holds. A page below another one could not lay it out
/// when the phone is turned.
class _LineAbove extends StatefulWidget {
  const _LineAbove({required this.line, required this.child});

  final Widget line;
  final Widget child;

  @override
  State<_LineAbove> createState() => _LineAboveState();
}

class _LineAboveState extends State<_LineAbove> {
  final _overlay = OverlayPortalController()..show();

  @override
  Widget build(BuildContext context) => OverlayPortal.overlayChildLayoutBuilder(
    controller: _overlay,
    overlayChildBuilder: (context, layout) {
      final top = MatrixUtils.transformPoint(
        layout.childPaintTransform,
        Offset.zero,
      ).dy;
      return Positioned(
        left: 0,
        right: 0,
        bottom: layout.overlaySize.height - top,
        child: IgnorePointer(child: widget.line),
      );
    },
    child: widget.child,
  );
}

class _HoldLine extends StatelessWidget {
  const _HoldLine(this.text, this.progress);

  final String text;
  final double progress;

  @override
  Widget build(BuildContext context) => Material(
    color: RescueColors.redHeld,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ProgressBar(progress),
        Padding(
          padding: const EdgeInsets.all(RescueSpace.edge),
          child: Text(
            text,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(color: RescueColors.paper),
          ),
        ),
      ],
    ),
  );
}

/// A white line that grows in a dark frame. Without the frame, nobody would see
/// it above a white page.
class _ProgressBar extends StatelessWidget {
  const _ProgressBar(this.progress, {this.corners = BorderRadius.zero});

  static const height = 18.0;
  static const _steps = 3;

  final double progress;
  final BorderRadius corners;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(color: RescueColors.ink, borderRadius: corners),
    padding: const EdgeInsets.all(RescueSpace.xs),
    child: FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      // Without movement, it grows in a few steps.
      widthFactor: MediaQuery.disableAnimationsOf(context)
          ? (progress * _steps).ceil() / _steps
          : progress,
      child: const ColoredBox(color: RescueColors.paper),
    ),
  );
}
