import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/background_work.dart' as background;

void main() => runApp(const RescueMeshApp());

/// Android starts this by its name, see `PlannedWork.kt`.
@pragma('vm:entry-point')
Future<void> workInBackground() => background.workInBackground();
