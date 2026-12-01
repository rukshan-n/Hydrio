/// Headline shown on the Today screen for the current hydration progress.
///
/// Thresholds: < 50% getting started, 50–79% good progress,
/// 80–99% almost there, 100%+ goal reached. Always encouraging in tone.
String progressHeadline(int consumedMl, int targetMl) {
  if (targetMl > 0 && consumedMl >= targetMl) return 'Goal reached! 🎉';
  final pct = targetMl > 0 ? consumedMl / targetMl : 0.0;
  if (pct < 0.5) return 'Let’s get started -';
  if (pct < 0.8) return 'Good progress! ';
  return 'Almost there! ';
}
