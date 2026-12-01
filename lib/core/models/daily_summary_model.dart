class DailySummary {
  final String dayKey; // Format: "YYYY-MM-DD"
  final int targetMl; // The day's full target, including any extra
  final int totalMl;
  final double completionPct; // e.g., 0.85 for 85%
  final String status; // "success" or "missed"
  final int exerciseMinutes;
  final bool hotDay;
  final int extraMl; // Water added to the base target by adjustments

  const DailySummary({
    required this.dayKey,
    required this.targetMl,
    required this.totalMl,
    required this.completionPct,
    required this.status,
    this.exerciseMinutes = 0,
    this.hotDay = false,
    this.extraMl = 0,
  });

  bool get isAdjusted => exerciseMinutes > 0 || hotDay;

  Map<String, dynamic> toMap() {
    return {
      'day_key': dayKey,
      'target_ml': targetMl,
      'total_ml': totalMl,
      'completion_pct': completionPct,
      'status': status,
      'exercise_minutes': exerciseMinutes,
      'hot_day': hotDay ? 1 : 0,
      'extra_ml': extraMl,
    };
  }

  factory DailySummary.fromMap(Map<String, dynamic> map) {
    return DailySummary(
      dayKey: map['day_key'] as String,
      targetMl: map['target_ml'] as int,
      totalMl: map['total_ml'] as int,
      completionPct: (map['completion_pct'] as num).toDouble(),
      status: map['status'] as String,
      exerciseMinutes: map['exercise_minutes'] as int? ?? 0,
      hotDay: (map['hot_day'] as int? ?? 0) == 1,
      extraMl: map['extra_ml'] as int? ?? 0,
    );
  }

  DailySummary copyWith({
    String? dayKey,
    int? targetMl,
    int? totalMl,
    double? completionPct,
    String? status,
    int? exerciseMinutes,
    bool? hotDay,
    int? extraMl,
  }) {
    return DailySummary(
      dayKey: dayKey ?? this.dayKey,
      targetMl: targetMl ?? this.targetMl,
      totalMl: totalMl ?? this.totalMl,
      completionPct: completionPct ?? this.completionPct,
      status: status ?? this.status,
      exerciseMinutes: exerciseMinutes ?? this.exerciseMinutes,
      hotDay: hotDay ?? this.hotDay,
      extraMl: extraMl ?? this.extraMl,
    );
  }
}
