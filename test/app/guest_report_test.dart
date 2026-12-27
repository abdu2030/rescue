import 'package:flutter_test/flutter_test.dart';

import '../support/guest_walk.dart';

/// The other half of the walk in guest_screens_test.dart.
void main() {
  setUpGuest();

  testWidgets(
    'a guest can use every page of a new report, also with double text',
    (tester) async {
      final pages = await walkAsGuest(
        tester,
        from: ['Other'],
        isOutside: (title) =>
            title != withoutTitle && !reportPages.contains(title),
      );
      expect(pages, containsAll(reportPages));
      expect(guestPages, containsAll(pages));
    },
    timeout: guestWalkTime,
  );
}
