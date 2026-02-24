import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_database/firebase_database.dart';
import '../models/health_data.dart';

class Esp32Service extends ChangeNotifier {
  String _esp32Ip = '';
  HealthData _data = HealthData.empty();
  bool _connected = false;
  bool _firebaseMode = false;
  Timer? _timer;
  StreamSubscription? _firebaseSub;
  final List<HealthData> _history = [];
  static const int maxHistory = 30;
  int _failCount = 0;
  static const int _maxFails = 5;  // Need 5 consecutive failures to go offline
  DateTime? _lastSuccess;

  HealthData get data => _data;
  bool get connected => _connected;
  bool get firebaseMode => _firebaseMode;
  String get esp32Ip => _esp32Ip;
  List<HealthData> get history => List.unmodifiable(_history);

  String get modeLabel => _firebaseMode ? 'Cloud' : (_esp32Ip.isNotEmpty ? 'WiFi' : 'Offline');

  void setIp(String ip) {
    _firebaseSub?.cancel();
    _timer?.cancel();
    _esp32Ip = ip.trim();
    _firebaseMode = false;
    _connected = false;
    _failCount = 0;
    _lastSuccess = null;
    _history.clear();
    notifyListeners();
    if (_esp32Ip.isNotEmpty) _startPolling();
  }

  void connectViaFirebase() {
    _timer?.cancel();
    _firebaseSub?.cancel();
    _esp32Ip = '';
    _firebaseMode = true;
    _connected = false;
    _failCount = 0;
    _lastSuccess = null;
    _history.clear();
    notifyListeners();
    _startFirebaseStream();
  }

  void _startPolling() {
    _fetchData();
    // Poll every 3 seconds — gives ESP32 time to respond
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _fetchData());
  }

  void _startFirebaseStream() {
    debugPrint('🔥 Firebase: Connecting to devices/esp32...');
    
    final ref = FirebaseDatabase.instance.ref('devices/esp32');
    
    // Keep synced locally for better reliability
    ref.keepSynced(true);
    
    _firebaseSub = ref.onValue.listen((event) {
      if (event.snapshot.exists && event.snapshot.value != null) {
        try {
          final map = Map<String, dynamic>.from(event.snapshot.value as Map);
          _data = HealthData(
            bpm: _toInt(map['bpm']),
            spo2: _toInt(map['spo2']),
            temp: _toDouble(map['temp']),
            posture: map['posture']?.toString() ?? 'UNKNOWN',
            fingerPresent: map['fingerPresent'] == true,
            fallDetected: map['fallDetected'] == true,
            hyperStatus: map['hyperStatus']?.toString() ?? 'CALCULATING',
            apneaStatus: map['apneaStatus']?.toString() ?? 'CALCULATING',
            stressStatus: map['stressStatus']?.toString() ?? 'CALCULATING',
            fallRiskStatus: map['fallRiskStatus']?.toString() ?? 'CALCULATING',
          );
          _connected = true;
          _failCount = 0;
          _lastSuccess = DateTime.now();
          _history.add(_data);
          if (_history.length > maxHistory) _history.removeAt(0);
          notifyListeners();
        } catch (e) {
          debugPrint('🔥 Firebase: Parse error - $e');
        }
      }
    }, onError: (error) {
      debugPrint('🔥 Firebase: Stream error - $error');
      // Auto-reconnect after 3 seconds
      Future.delayed(const Duration(seconds: 3), () {
        if (_firebaseMode) {
          debugPrint('🔥 Firebase: Reconnecting...');
          _firebaseSub?.cancel();
          _startFirebaseStream();
        }
      });
    });
    
    // Timeout: if no data after 10 seconds, try reconnect
    Future.delayed(const Duration(seconds: 10), () {
      if (_firebaseMode && _lastSuccess == null) {
        debugPrint('🔥 Firebase: No data received, reconnecting...');
        _firebaseSub?.cancel();
        _startFirebaseStream();
      }
    });
  }

  int _toInt(dynamic val) {
    if (val == null) return 0;
    if (val is int) return val;
    if (val is double) return val.toInt();
    if (val is String) return int.tryParse(val) ?? 0;
    return (val as num).toInt();
  }

  double _toDouble(dynamic val) {
    if (val == null) return 0.0;
    if (val is double) return val;
    if (val is int) return val.toDouble();
    if (val is String) return double.tryParse(val) ?? 0.0;
    return (val as num).toDouble();
  }

  Future<void> _fetchData() async {
    if (_esp32Ip.isEmpty) return;
    try {
      final uri = Uri.parse('http://$_esp32Ip/data');
      final response = await http.get(uri).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        _data = HealthData.fromJson(json);
        _connected = true;
        _failCount = 0;
        _lastSuccess = DateTime.now();
        _history.add(_data);
        if (_history.length > maxHistory) _history.removeAt(0);
      } else {
        _failCount++;
        if (_failCount >= _maxFails) _connected = false;
      }
    } catch (_) {
      _failCount++;
      if (_failCount >= _maxFails) _connected = false;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _firebaseSub?.cancel();
    super.dispose();
  }
}
