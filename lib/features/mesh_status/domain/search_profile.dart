/// How hard this phone looks for others. More finds them faster and further
/// away, and needs more battery.
enum SearchProfile {
  /// While the app is open.
  normal(isLowPower: true),

  /// While the app is open, in an exercise. People stand there and wait for it.
  exercise,

  /// During an SOS, also while nobody looks at the phone.
  urgent(worksInBackground: true);

  const SearchProfile({
    this.isLowPower = false,
    this.worksInBackground = false,
  });

  final bool isLowPower;
  final bool worksInBackground;
}
