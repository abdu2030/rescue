import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';

import '../support/screen_picture.dart';
import '../support/shown_maps.dart';

/// The page with the offline maps. New pictures:
/// `flutter test test/pictures --update-goldens`.
void main() {
  final addis = shownEdition();
  final older = shownEdition(version: 2, madeOn: DateTime.utc(2026, 6, 20));
  final adama = shownEdition(
    areaId: 'adama',
    name: 'Adama',
    version: 1,
    megabytes: 21,
  );

  void picture(String name, ShownMaps maps) => testWidgets(
    name,
    (tester) => takePictures(tester, 'maps_$name', maps.screen),
  );

  picture('unknown', ShownMaps()..knowsOffers = false);

  picture(
    'none',
    ShownMaps(
      areas: [
        MapArea(id: 'adama', update: adama),
        MapArea(id: 'addis', update: addis),
      ],
    ),
  );

  picture(
    'loading',
    ShownMaps(
      areas: [
        MapArea(
          id: 'adama',
          loading: shownLoading(adama, megabytes: 0),
          hold: MapHold.turn,
        ),
        MapArea(id: 'addis', active: older, loading: shownLoading(addis)),
      ],
    ),
  );

  picture(
    'waiting',
    ShownMaps(
      areas: [
        MapArea(
          id: 'adama',
          loading: shownLoading(adama, megabytes: 4),
          hold: MapHold.paused,
        ),
        MapArea(id: 'addis', loading: shownLoading(addis), hold: MapHold.wifi),
        MapArea(
          id: 'gondar',
          loading: shownLoading(
            shownEdition(areaId: 'gondar', name: 'Gondar', version: 1),
            isRetry: true,
          ),
          hold: MapHold.server,
        ),
      ],
    )..nextTryAt = DateTime(2026, 8, 5, 12, 4),
  );

  picture(
    'saved',
    ShownMaps(
      areas: [
        MapArea(id: 'adama', active: adama),
        MapArea(id: 'addis', active: addis, earlier: older),
      ],
    ),
  );

  picture(
    'warnings',
    ShownMaps(
      areas: [
        MapArea(id: 'addis', active: older, update: addis),
        MapArea(
          id: 'gondar',
          active: shownEdition(
            areaId: 'gondar',
            name: 'Gondar',
            madeOn: DateTime.utc(2026, 1, 4),
            endsOn: DateTime.utc(2026, 7, 31),
          ),
        ),
        MapArea(id: 'adama', active: adama, withdrawnAt: DateTime(2026, 8, 4)),
      ],
    ),
  );

  picture(
    'refused',
    ShownMaps(
      areas: [
        MapArea(
          id: 'addis',
          active: older,
          update: addis,
          refused: shownRefusal(addis, MapState.returned),
        ),
        MapArea(
          id: 'adama',
          update: adama,
          refused: shownRefusal(adama, MapState.damaged),
        ),
      ],
    )..hasFailed = true,
  );
}
