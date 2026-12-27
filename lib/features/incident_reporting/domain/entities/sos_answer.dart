import '../../../../core/protocol/incident_payload.dart';

/// Asked one after the other, once the SOS is safe. Every one can be skipped.
enum SosQuestion { whatHappened, canYouMove, howManyPeople, isDangerNear }

/// Something the person adds to an SOS that is already saved.
sealed class SosAnswer {
  const SosAnswer();
}

class WhatHappened extends SosAnswer {
  const WhatHappened(this.type);

  final IncidentType type;
}

class CanYouMove extends SosAnswer {
  const CanYouMove(this.mobility);

  final PersonMobility mobility;
}

class HowManyPeople extends SosAnswer {
  const HowManyPeople(this.count, {this.orMore = false});

  final int count;
  final bool orMore;
}

class IsDangerNear extends SosAnswer {
  const IsDangerNear({required this.isNear});

  final bool isNear;
}

/// In the person's own words, because the app cannot read the position yet.
class WhereYouAre extends SosAnswer {
  const WhereYouAre(this.place);

  final String place;
}
