import 'package:flutter/widgets.dart';

/// What is proven about the way of a saved SOS or report. `proven` says how far
/// it came, and is null until somebody has confirmed something.
typedef IncidentWay = ({String? proven, Widget way});

/// Builds a page again whenever more is proven about the incident with this id,
/// which is null until it is saved. The page gets null while nothing is known.
typedef FollowIncident =
    Widget Function(
      String? incidentId,
      Widget Function(IncidentWay? way) build,
    );
