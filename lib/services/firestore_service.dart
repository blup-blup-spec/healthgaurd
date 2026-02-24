import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/health_data.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Save a health reading under the current user's document
  Future<void> saveHealthReading(HealthData data) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final userRef = _db.collection('users').doc(user.uid);

    // Update user profile info
    await userRef.set({
      'displayName': user.displayName ?? 'Unknown',
      'email': user.email ?? '',
      'lastSeen': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    // Save latest vitals (always overwritten with newest data)
    await userRef.collection('vitals').doc('latest').set({
      'bpm': data.bpm,
      'spo2': data.spo2,
      'temp': data.temp,
      'posture': data.posture,
      'fingerPresent': data.fingerPresent,
      'fallDetected': data.fallDetected,
      'hyperStatus': data.hyperStatus,
      'apneaStatus': data.apneaStatus,
      'stressStatus': data.stressStatus,
      'fallRiskStatus': data.fallRiskStatus,
      'timestamp': FieldValue.serverTimestamp(),
    });

    // Also save to history (timestamped log)
    await userRef.collection('vitals_history').add({
      'bpm': data.bpm,
      'spo2': data.spo2,
      'temp': data.temp,
      'posture': data.posture,
      'fingerPresent': data.fingerPresent,
      'fallDetected': data.fallDetected,
      'hyperStatus': data.hyperStatus,
      'apneaStatus': data.apneaStatus,
      'stressStatus': data.stressStatus,
      'fallRiskStatus': data.fallRiskStatus,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  /// Stream the latest vitals for a specific user (for monitoring)
  Stream<Map<String, dynamic>?> streamLatestVitals(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('vitals')
        .doc('latest')
        .snapshots()
        .map((snap) => snap.data());
  }

  /// Get all registered users (for a monitoring dashboard)
  Stream<QuerySnapshot> streamAllUsers() {
    return _db.collection('users').orderBy('lastSeen', descending: true).snapshots();
  }

  /// Get vitals history for a user (last 50 readings)
  Future<List<Map<String, dynamic>>> getVitalsHistory(String uid) async {
    final snap = await _db
        .collection('users')
        .doc(uid)
        .collection('vitals_history')
        .orderBy('timestamp', descending: true)
        .limit(50)
        .get();
    return snap.docs.map((d) => d.data()).toList();
  }
}
