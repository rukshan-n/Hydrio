/// Recommended daily water target, in mL.
///
/// Per the spec the target depends on gender only; age has no effect.
/// Female 2,200 mL, Male 3,000 mL, anything else 2,500 mL.
int recommendedDailyTargetMl(String gender) {
  switch (gender.toLowerCase()) {
    case 'female':
      return 2200;
    case 'male':
      return 3000;
    default:
      return 2500;
  }
}

/// Extra water for [exercisePerStepMinutes] minutes of exercise.
const int exercisePerStepMl = 350;
const int exercisePerStepMinutes = 30;

/// The exercise extra is rounded to a multiple of this.
const int exerciseRoundingMl = 50;

/// Flat extra water for a hot day.
const int hotDayExtraMl = 500;

/// Adjustments never raise a day's target above this.
const int maxAdjustedTargetMl = 6000;

/// Most exercise minutes that can be recorded for one day.
const int maxExerciseMinutes = 240;

/// How a day's target is made up, in mL.
class TargetBreakdown {
  /// The recommended or custom target, before adjustments.
  final int baseMl;
  final int exerciseMl;
  final int hotDayMl;

  /// The water actually added, which the ceiling may reduce.
  final int extraMl;

  const TargetBreakdown({
    required this.baseMl,
    required this.exerciseMl,
    required this.hotDayMl,
    required this.extraMl,
  });

  int get targetMl => baseMl + extraMl;

  /// Whether the ceiling reduced the extra.
  bool get isCapped => extraMl < exerciseMl + hotDayMl;
}

/// Water added for [minutes] of exercise, rounded to the nearest
/// [exerciseRoundingMl].
int exerciseExtraMl(int minutes) {
  if (minutes <= 0) return 0;
  final raw = minutes * exercisePerStepMl / exercisePerStepMinutes;
  return (raw / exerciseRoundingMl).round() * exerciseRoundingMl;
}

/// Applies a day's adjustments to [baseMl]. The base is never lowered.
TargetBreakdown calculateTargetBreakdown({
  required int baseMl,
  int exerciseMinutes = 0,
  bool hotDay = false,
}) {
  final exerciseMl = exerciseExtraMl(exerciseMinutes);
  final hotMl = hotDay ? hotDayExtraMl : 0;
  final room = baseMl < maxAdjustedTargetMl ? maxAdjustedTargetMl - baseMl : 0;
  final wanted = exerciseMl + hotMl;
  return TargetBreakdown(
    baseMl: baseMl,
    exerciseMl: exerciseMl,
    hotDayMl: hotMl,
    extraMl: wanted < room ? wanted : room,
  );
}
