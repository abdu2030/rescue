import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Builds again twice a minute, so that "12 min ago" stays true. Only while the
/// app is visible.
class AgeBuilder extends StatefulWidget {
  const AgeBuilder({super.key, required this.builder});

  final WidgetBuilder builder;

  @override
  State<AgeBuilder> createState() => _AgeBuilderState();
}

class _AgeBuilderState extends State<AgeBuilder> {
  late final AppLifecycleListener _lifecycle;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onShow: () => setState(_start),
      onHide: () => _timer?.cancel(),
    );
    _start();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => setState(() {}),
    );
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
