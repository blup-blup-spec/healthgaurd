class HealthData {
  final int bpm;
  final int spo2;
  final double temp;
  final String posture;
  final bool fingerPresent;
  final bool fallDetected;
  final String hyperStatus;
  final String apneaStatus;
  final String stressStatus;
  final String fallRiskStatus;

  HealthData({
    required this.bpm,
    required this.spo2,
    required this.temp,
    required this.posture,
    required this.fingerPresent,
    required this.fallDetected,
    required this.hyperStatus,
    required this.apneaStatus,
    required this.stressStatus,
    required this.fallRiskStatus,
  });

  factory HealthData.fromJson(Map<String, dynamic> json) {
    return HealthData(
      bpm: json['bpm'] ?? 0,
      spo2: json['spo2'] ?? 0,
      temp: (json['temp'] is int)
          ? (json['temp'] as int).toDouble()
          : (json['temp'] ?? 0.0).toDouble(),
      posture: json['posture'] ?? 'UNKNOWN',
      fingerPresent: json['finger'] == 'YES',
      fallDetected: json['fall'] == 'YES',
      hyperStatus: json['hyper'] ?? 'CALCULATING',
      apneaStatus: json['apnea'] ?? 'CALCULATING',
      stressStatus: json['stress'] ?? 'CALCULATING',
      fallRiskStatus: json['fallrisk'] ?? 'CALCULATING',
    );
  }

  factory HealthData.empty() {
    return HealthData(
      bpm: 0,
      spo2: 0,
      temp: 0.0,
      posture: '--',
      fingerPresent: false,
      fallDetected: false,
      hyperStatus: 'CALCULATING',
      apneaStatus: 'CALCULATING',
      stressStatus: 'CALCULATING',
      fallRiskStatus: 'CALCULATING',
    );
  }
}
