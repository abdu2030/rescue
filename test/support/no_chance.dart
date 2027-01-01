import 'dart:math';

/// Pauses have exactly the planned length with it.
class NoChance implements Random {
  @override
  double nextDouble() => 0.5;

  @override
  bool nextBool() => false;

  @override
  int nextInt(int max) => 0;
}
