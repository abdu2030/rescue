import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/age_builder.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../l10n/texts.dart';
import '../map_tools.dart';
import '../widgets/places_list.dart';

class PlacesPage extends StatelessWidget {
  const PlacesPage({super.key, required this.tools});

  final MapTools tools;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: tools.controller,
    builder: (context, _) => AgeBuilder(
      builder: (context) => RescueDetailPage(
        title: context.texts.mapAllPlaces,
        children: [PlacesList(tools: tools)],
      ),
    ),
  );
}
