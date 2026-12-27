import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Ignores touches in its first moment.
///
/// Somebody in danger taps more than once. The second tap must not press what
/// has just appeared under the finger.
class TouchPause extends StatefulWidget {
  const TouchPause({super.key, required this.child});

  static const time = Duration(milliseconds: 500);

  final Widget child;

  @override
  State<TouchPause> createState() => _TouchPauseState();
}

class _TouchPauseState extends State<TouchPause> {
  late final Timer _pause;
  bool _isOver = false;

  @override
  void initState() {
    super.initState();
    _pause = Timer(TouchPause.time, () => setState(() => _isOver = true));
  }

  @override
  void dispose() {
    _pause.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AbsorbPointer(absorbing: !_isOver, child: widget.child);
}
