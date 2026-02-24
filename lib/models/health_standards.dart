/// Activity modes for adjusting health thresholds during exercise
enum ActivityMode {
  resting,    // Normal/sedentary (default)
  walking,    // Light activity
  exercise,   // Moderate exercise (gym, jogging)
  sports,     // Intense sports (running, HIIT, competitive)
}

/// Extension to get display name and HR multiplier
extension ActivityModeExt on ActivityMode {
  String get label {
    switch (this) {
      case ActivityMode.resting:  return 'Resting';
      case ActivityMode.walking:  return 'Walking';
      case ActivityMode.exercise: return 'Exercise';
      case ActivityMode.sports:   return 'Sports';
    }
  }

  String get icon {
    switch (this) {
      case ActivityMode.resting:  return '🛋️';
      case ActivityMode.walking:  return '🚶';
      case ActivityMode.exercise: return '🏋️';
      case ActivityMode.sports:   return '⚽';
    }
  }

  /// HR max multiplier — higher activity = higher acceptable HR
  double get hrMaxMultiplier {
    switch (this) {
      case ActivityMode.resting:  return 1.0;
      case ActivityMode.walking:  return 1.25; // 25% higher
      case ActivityMode.exercise: return 1.55; // 55% higher
      case ActivityMode.sports:   return 1.80; // 80% higher
    }
  }

  /// Stress HR threshold multiplier
  double get stressMultiplier {
    switch (this) {
      case ActivityMode.resting:  return 1.0;
      case ActivityMode.walking:  return 1.20;
      case ActivityMode.exercise: return 1.45;
      case ActivityMode.sports:   return 1.70;
    }
  }
}

/// Age-based health standards for personalized monitoring
class HealthStandards {
  final String ageGroup;
  final int minHR;
  final int maxHR;
  final int minSpO2;
  final double minTemp;
  final double maxTemp;
  final int hypertensionHR;
  final int highRiskHR;
  final int apneaSpO2Warn;
  final int apneaSpO2Danger;
  final int stressHRWarn;
  final int stressHRHigh;

  const HealthStandards({
    required this.ageGroup,
    required this.minHR, required this.maxHR,
    required this.minSpO2,
    required this.minTemp, required this.maxTemp,
    required this.hypertensionHR, required this.highRiskHR,
    required this.apneaSpO2Warn, required this.apneaSpO2Danger,
    required this.stressHRWarn, required this.stressHRHigh,
  });

  /// Get age-appropriate health standards
  static HealthStandards forAge(int age) {
    if (age <= 2) {
      return const HealthStandards(
        ageGroup: 'Infant (0–2)',
        minHR: 100, maxHR: 160, minSpO2: 95,
        minTemp: 36.0, maxTemp: 37.5,
        hypertensionHR: 140, highRiskHR: 160,
        apneaSpO2Warn: 94, apneaSpO2Danger: 90,
        stressHRWarn: 150, stressHRHigh: 170,
      );
    } else if (age <= 5) {
      return const HealthStandards(
        ageGroup: 'Toddler (3–5)',
        minHR: 80, maxHR: 130, minSpO2: 95,
        minTemp: 36.0, maxTemp: 37.5,
        hypertensionHR: 120, highRiskHR: 140,
        apneaSpO2Warn: 94, apneaSpO2Danger: 90,
        stressHRWarn: 130, stressHRHigh: 150,
      );
    } else if (age <= 12) {
      return const HealthStandards(
        ageGroup: 'Child (6–12)',
        minHR: 70, maxHR: 120, minSpO2: 95,
        minTemp: 36.1, maxTemp: 37.2,
        hypertensionHR: 110, highRiskHR: 130,
        apneaSpO2Warn: 94, apneaSpO2Danger: 91,
        stressHRWarn: 115, stressHRHigh: 135,
      );
    } else if (age <= 17) {
      return const HealthStandards(
        ageGroup: 'Teen (13–17)',
        minHR: 60, maxHR: 100, minSpO2: 95,
        minTemp: 36.1, maxTemp: 37.2,
        hypertensionHR: 95, highRiskHR: 110,
        apneaSpO2Warn: 94, apneaSpO2Danger: 91,
        stressHRWarn: 100, stressHRHigh: 120,
      );
    } else if (age <= 35) {
      return const HealthStandards(
        ageGroup: 'Young Adult (18–35)',
        minHR: 60, maxHR: 100, minSpO2: 95,
        minTemp: 36.1, maxTemp: 37.2,
        hypertensionHR: 90, highRiskHR: 105,
        apneaSpO2Warn: 94, apneaSpO2Danger: 91,
        stressHRWarn: 95, stressHRHigh: 110,
      );
    } else if (age <= 55) {
      return const HealthStandards(
        ageGroup: 'Adult (36–55)',
        minHR: 60, maxHR: 100, minSpO2: 94,
        minTemp: 36.0, maxTemp: 37.2,
        hypertensionHR: 88, highRiskHR: 100,
        apneaSpO2Warn: 93, apneaSpO2Danger: 90,
        stressHRWarn: 92, stressHRHigh: 105,
      );
    } else if (age <= 70) {
      return const HealthStandards(
        ageGroup: 'Senior (56–70)',
        minHR: 60, maxHR: 100, minSpO2: 93,
        minTemp: 35.8, maxTemp: 37.0,
        hypertensionHR: 85, highRiskHR: 95,
        apneaSpO2Warn: 92, apneaSpO2Danger: 89,
        stressHRWarn: 88, stressHRHigh: 100,
      );
    } else {
      return const HealthStandards(
        ageGroup: 'Elderly (70+)',
        minHR: 60, maxHR: 100, minSpO2: 92,
        minTemp: 35.5, maxTemp: 37.0,
        hypertensionHR: 82, highRiskHR: 92,
        apneaSpO2Warn: 91, apneaSpO2Danger: 88,
        stressHRWarn: 85, stressHRHigh: 95,
      );
    }
  }

  // ── Activity-adjusted thresholds ──
  int _adjMaxHR(ActivityMode m) => (maxHR * m.hrMaxMultiplier).round();
  int _adjHighRiskHR(ActivityMode m) => (highRiskHR * m.hrMaxMultiplier).round();
  int _adjHyperHR(ActivityMode m) => (hypertensionHR * m.hrMaxMultiplier).round();
  int _adjStressWarn(ActivityMode m) => (stressHRWarn * m.stressMultiplier).round();
  int _adjStressHigh(ActivityMode m) => (stressHRHigh * m.stressMultiplier).round();

  /// Evaluate heart rate (activity-aware)
  String evaluateHR(int bpm, [ActivityMode mode = ActivityMode.resting]) {
    if (bpm == 0) return 'NO DATA';
    if (bpm < minHR) return 'LOW (Bradycardia)';
    if (bpm > _adjHighRiskHR(mode)) return 'HIGH RISK';
    if (bpm > _adjMaxHR(mode)) return 'ELEVATED';
    return 'NORMAL';
  }

  /// Evaluate SpO2
  String evaluateSpO2(int spo2) {
    if (spo2 == 0) return 'NO DATA';
    if (spo2 < apneaSpO2Danger) return 'CRITICAL';
    if (spo2 < apneaSpO2Warn) return 'LOW';
    if (spo2 >= minSpO2) return 'NORMAL';
    return 'BORDERLINE';
  }

  /// Evaluate body temperature
  String evaluateTemp(double temp) {
    if (temp <= 0) return 'NO DATA';
    if (temp < minTemp) return 'LOW (Hypothermia)';
    if (temp > maxTemp + 1.0) return 'HIGH FEVER';
    if (temp > maxTemp) return 'MILD FEVER';
    return 'NORMAL';
  }

  /// Evaluate hypertension risk (activity-aware)
  String evaluateHypertension(int avgHR, [ActivityMode mode = ActivityMode.resting]) {
    if (avgHR == 0) return 'NO DATA';
    if (avgHR < _adjHyperHR(mode)) return 'NORMAL (5%)';
    if (avgHR < _adjHighRiskHR(mode)) return 'ELEVATED (25%)';
    return 'HIGH RISK (60%)';
  }

  /// Evaluate sleep apnea risk
  String evaluateApnea(int spo2, String posture) {
    if (spo2 == 0) return 'NO DATA';
    if (spo2 > minSpO2 && posture == 'STAND') return 'LOW (5%)';
    if (spo2 > apneaSpO2Warn) return 'MEDIUM (30%)';
    return 'HIGH (70%)';
  }

  /// Evaluate stress level (activity-aware)
  String evaluateStress(int hr, int spo2, [ActivityMode mode = ActivityMode.resting]) {
    if (hr == 0) return 'NO DATA';
    if (hr < _adjStressWarn(mode) && spo2 > minSpO2) return 'NORMAL';
    if (hr < _adjStressHigh(mode)) return 'MODERATE';
    return 'HIGH';
  }

  /// ⚠️ CHECK IF VITALS ARE CRITICAL (triggers emergency)
  /// Returns a list of critical alerts. Empty = all OK.
  List<String> checkCritical(int bpm, int spo2, double temp, bool fallDetected,
      [ActivityMode mode = ActivityMode.resting]) {
    final alerts = <String>[];
    if (bpm > 0 && bpm < 40) alerts.add('CRITICAL: Heart rate dangerously low ($bpm BPM)');
    if (bpm > _adjHighRiskHR(mode) + 20) alerts.add('CRITICAL: Heart rate dangerously high ($bpm BPM)');
    if (spo2 > 0 && spo2 < apneaSpO2Danger) alerts.add('CRITICAL: Blood oxygen dangerously low ($spo2%)');
    if (temp > 0 && temp > maxTemp + 1.5) alerts.add('CRITICAL: Very high fever (${temp.toStringAsFixed(1)}°C)');
    if (temp > 0 && temp < minTemp - 1.0) alerts.add('CRITICAL: Severe hypothermia (${temp.toStringAsFixed(1)}°C)');
    if (fallDetected) alerts.add('CRITICAL: Fall detected!');
    return alerts;
  }

  /// Get normal ranges as map
  Map<String, String> normalRanges([ActivityMode mode = ActivityMode.resting]) {
    return {
      'Heart Rate': '$minHR – ${_adjMaxHR(mode)} BPM',
      'SpO2': '≥ $minSpO2%',
      'Temperature': '${minTemp.toStringAsFixed(1)} – ${maxTemp.toStringAsFixed(1)}°C',
    };
  }
}
