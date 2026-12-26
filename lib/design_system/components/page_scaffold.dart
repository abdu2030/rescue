import 'package:material_ui/material_ui.dart';

class RescuePageScaffold extends StatelessWidget {
  const RescuePageScaffold({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final horizontal = constraints.maxWidth >= 600 ? 32.0 : 16.0;
          return ListView(
            padding: EdgeInsets.fromLTRB(horizontal, 16, horizontal, 24),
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
      appBar: AppBar(title: Text(title)),
      body: RescuePageScaffold(children: children),
    );
  }
}
