import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_space.dart';
import 'rescue_app_bar.dart';

class RescuePageScaffold extends StatelessWidget {
  const RescuePageScaffold({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final horizontal = constraints.maxWidth >= 600
              ? RescueSpace.edge * 2
              : RescueSpace.edge;
          return ListView(
            padding: EdgeInsets.fromLTRB(
              horizontal,
              RescueSpace.edge,
              horizontal,
              RescueSpace.l,
            ),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: children,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class RescueDetailPage extends StatelessWidget {
  const RescueDetailPage({
    super.key,
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: RescueAppBar(title),
      body: RescuePageScaffold(children: children),
    );
  }
}
