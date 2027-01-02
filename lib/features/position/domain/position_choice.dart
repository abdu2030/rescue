/// What somebody can say about where they are (MAP-003).
enum PositionChoice {
  /// As exactly as the phone can measure it.
  exact,

  /// Only the area, about 500 m around.
  roughly,

  /// A point that they choose on a map.
  pin,
  none,
}

/// Why the phone has no position.
enum PositionProblem {
  /// Android has to ask the person first.
  needsPermission,

  /// Only the settings of the phone can allow it.
  blocked,

  /// It is off for the whole phone.
  off,

  /// This phone has nothing that measures it.
  missing,

  /// It measured for a while without a result.
  notFound;

  /// Only somebody who holds the phone can change it.
  bool get isForThePerson => switch (this) {
    needsPermission || blocked || off => true,
    missing || notFound => false,
  };
}
