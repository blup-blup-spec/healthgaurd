import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/esp32_service.dart';
import '../theme/app_theme.dart';
import '../models/health_data.dart';
import '../models/health_standards.dart';
import 'chat_screen.dart';
import 'profile_screen.dart';
import 'location_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _navIndex = 0;
  final _ipCtrl = TextEditingController();
  final _emergencyCtrl = TextEditingController();
  final _emergencyEmailCtrl = TextEditingController();
  String _emergencyNumber = '';
  String _emergencyEmail = '';
  int _userAge = 25;
  HealthStandards _standards = HealthStandards.forAge(25);
  ActivityMode _activityMode = ActivityMode.resting;
  DateTime? _lastAlertTime; // prevent spamming alerts
  bool _alertDialogShowing = false;

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  Future<void> _loadUserProfile() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
    if (doc.exists) {
      final data = doc.data()!;
      setState(() {
        if (data['age'] != null) {
          _userAge = (data['age'] as num).toInt();
          _standards = HealthStandards.forAge(_userAge);
        }
        if (data['emergencyNumber'] != null) {
          _emergencyNumber = data['emergencyNumber'] as String;
        }
        if (data['emergencyEmail'] != null) {
          _emergencyEmail = data['emergencyEmail'] as String;
        }
      });
    }
  }

  Future<void> _saveEmergencyContacts(String number, String email) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await FirebaseFirestore.instance.collection('users').doc(uid).set({
      'emergencyNumber': number,
      'emergencyEmail': email,
    }, SetOptions(merge: true));
    setState(() {
      _emergencyNumber = number;
      _emergencyEmail = email;
    });
  }

  Future<void> _callEmergency() async {
    if (_emergencyNumber.isEmpty) {
      _showSetEmergencyDialog();
      return;
    }
    final uri = Uri(scheme: 'tel', path: _emergencyNumber);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  /// Send emergency email with health summary
  Future<void> _sendEmergencyEmail(List<String> alerts, HealthData d) async {
    if (_emergencyEmail.isEmpty) return;
    final userName = FirebaseAuth.instance.currentUser?.displayName ?? 'User';
    final subject = Uri.encodeComponent('🚨 HEALTH EMERGENCY ALERT — $userName');
    final body = Uri.encodeComponent(
      '⚠️ EMERGENCY HEALTH ALERT\n'
      '━━━━━━━━━━━━━━━━━━━━━━━\n'
      'Patient: $userName\n'
      'Age: $_userAge (${_standards.ageGroup})\n'
      'Activity: ${_activityMode.label}\n'
      'Time: ${DateTime.now()}\n\n'
      '🔴 CRITICAL ALERTS:\n'
      '${alerts.join("\n")}\n\n'
      '📊 CURRENT VITALS:\n'
      'Heart Rate: ${d.bpm} BPM (Normal: ${_standards.minHR}–${_standards.maxHR})\n'
      'SpO2: ${d.spo2}% (Normal: ≥${_standards.minSpO2}%)\n'
      'Temperature: ${d.temp.toStringAsFixed(1)}°C (Normal: ${_standards.minTemp.toStringAsFixed(1)}–${_standards.maxTemp.toStringAsFixed(1)})\n'
      'Posture: ${d.posture}\n'
      'Fall Detected: ${d.fallDetected ? "YES" : "NO"}\n\n'
      '📋 HEALTH CONDITIONS:\n'
      'Hypertension: ${_standards.evaluateHypertension(d.bpm, _activityMode)}\n'
      'Sleep Apnea: ${_standards.evaluateApnea(d.spo2, d.posture)}\n'
      'Stress: ${_standards.evaluateStress(d.bpm, d.spo2, _activityMode)}\n'
      'Fall Risk: ${d.fallRiskStatus}\n\n'
      'This is an automated alert from HealthGuard Smart Arm Band.\n'
      'Please check on the patient immediately.'
    );
    final emailUri = Uri.parse('mailto:$_emergencyEmail?subject=$subject&body=$body');
    if (await canLaunchUrl(emailUri)) {
      await launchUrl(emailUri);
    }
  }

  /// Check vitals and trigger emergency if critical
  void _checkForEmergency(HealthData d) {
    if (!d.fingerPresent || d.bpm == 0) return; // no valid data
    if (_alertDialogShowing) return; // already showing alert
    // Cooldown: don't re-trigger within 60 seconds
    if (_lastAlertTime != null && DateTime.now().difference(_lastAlertTime!).inSeconds < 60) return;

    final alerts = _standards.checkCritical(d.bpm, d.spo2, d.temp, d.fallDetected, _activityMode);
    if (alerts.isEmpty) return;

    _lastAlertTime = DateTime.now();
    _alertDialogShowing = true;

    // Show alert dialog with countdown
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _EmergencyAlertDialog(
        alerts: alerts,
        data: d,
        onCall: () {
          Navigator.pop(ctx);
          _alertDialogShowing = false;
          _callEmergency();
          _sendEmergencyEmail(alerts, d);
        },
        onDismiss: () {
          Navigator.pop(ctx);
          _alertDialogShowing = false;
        },
      ),
    );
  }

  void _showSetEmergencyDialog() {
    _emergencyCtrl.text = _emergencyNumber;
    _emergencyEmailCtrl.text = _emergencyEmail;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.danger.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.emergency, color: AppTheme.danger, size: 20),
          ),
          const SizedBox(width: 10),
          const Text('Emergency Contacts', style: TextStyle(color: Colors.white, fontSize: 16)),
        ]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Auto-dial & email alert when vitals go critical.',
              style: TextStyle(color: AppTheme.mutedGrey, fontSize: 12)),
            const SizedBox(height: 14),
            TextField(
              controller: _emergencyCtrl,
              style: const TextStyle(color: Colors.white),
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                hintText: '+91 9876543210',
                labelText: 'Phone Number',
                labelStyle: const TextStyle(color: AppTheme.mutedGrey, fontSize: 12),
                prefixIcon: const Icon(Icons.phone, color: AppTheme.danger),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppTheme.cardBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppTheme.danger),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _emergencyEmailCtrl,
              style: const TextStyle(color: Colors.white),
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                hintText: 'emergency@email.com',
                labelText: 'Email (CSV report)',
                labelStyle: const TextStyle(color: AppTheme.mutedGrey, fontSize: 12),
                prefixIcon: const Icon(Icons.email, color: Colors.orange),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppTheme.cardBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.orange),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.mutedGrey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () {
              _saveEmergencyContacts(
                _emergencyCtrl.text.trim(),
                _emergencyEmailCtrl.text.trim(),
              );
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('✅ Emergency contacts saved!')),
              );
            },
            child: const Text('Save', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<Esp32Service>(
      builder: (context, esp, _) {
        final pages = [
          _buildHome(esp),
          _buildAnalysis(esp),
          const ChatScreen(),
          const LocationScreen(),
          const ProfileScreen(),
        ];

        return Scaffold(
          body: pages[_navIndex],
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: AppTheme.cardBg.withValues(alpha: 0.92),
              border: const Border(top: BorderSide(color: AppTheme.cardBorder)),
            ),
            child: BottomNavigationBar(
              currentIndex: _navIndex,
              onTap: (i) => setState(() => _navIndex = i),
              items: const [
                BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Home'),
                BottomNavigationBarItem(icon: Icon(Icons.insights), label: 'Analysis'),
                BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline), label: 'AI'),
                BottomNavigationBarItem(icon: Icon(Icons.location_on), label: 'GPS'),
                BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'Settings'),
              ],
            ),
          ),
        );
      },
    );
  }

  // ════════════════════ HOME TAB ════════════════════
  Widget _buildHome(Esp32Service esp) {
    final d = esp.data;
    // Auto-check for critical vitals every update
    if (esp.connected) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkForEmergency(d));
    }
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          // ── Header ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Health Monitor',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
                    Text(esp.connected ? 'Live Biometric Feed' : 'Tap to connect ESP32',
                      style: const TextStyle(fontSize: 13, color: AppTheme.mutedGrey)),
                  ]),
                  // ── Connection status ──
                  GestureDetector(
                    onTap: () => _showIpDialog(esp),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF111111),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFF222222)),
                      ),
                      child: Row(children: [
                        Icon(esp.firebaseMode ? Icons.cloud : Icons.wifi,
                          color: esp.connected ? AppTheme.primary : AppTheme.danger, size: 18),
                        const SizedBox(width: 6),
                        Text(esp.connected ? esp.modeLabel : 'Offline',
                          style: TextStyle(
                            color: esp.connected ? AppTheme.primary : AppTheme.danger,
                            fontSize: 12, fontWeight: FontWeight.bold)),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Emergency Call Button ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: GestureDetector(
                onTap: _callEmergency,
                onLongPress: _showSetEmergencyDialog,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppTheme.danger.withValues(alpha: 0.9), const Color(0xFFB91C1C)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(color: AppTheme.danger.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Row(children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.emergency, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('EMERGENCY CALL',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14, letterSpacing: 1)),
                        Text(
                          _emergencyNumber.isEmpty ? 'Long press to set number' : _emergencyNumber,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12)),
                      ]),
                    ),
                    const Icon(Icons.call, color: Colors.white, size: 26),
                  ]),
                ),
              ),
            ),
          ),

          // ══ Activity Mode Selector ══
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Icon(Icons.directions_run, color: AppTheme.primary, size: 16),
                      const SizedBox(width: 8),
                      const Text('ACTIVITY MODE',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold,
                          letterSpacing: 2, color: Color(0xFF6B7280))),
                      const Spacer(),
                      Text(_activityMode.label,
                        style: const TextStyle(color: AppTheme.primary, fontSize: 11, fontWeight: FontWeight.bold)),
                    ]),
                    const SizedBox(height: 4),
                    const Text('Set your activity to adjust health thresholds and prevent false alerts',
                      style: TextStyle(color: AppTheme.mutedGrey, fontSize: 10)),
                    const SizedBox(height: 10),
                    Row(
                      children: ActivityMode.values.map((mode) {
                        final selected = _activityMode == mode;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _activityMode = mode),
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: selected
                                  ? AppTheme.primary.withValues(alpha: 0.15)
                                  : const Color(0xFF0A0A0A),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: selected ? AppTheme.primary : const Color(0xFF222222),
                                  width: selected ? 1.5 : 1,
                                ),
                              ),
                              child: Column(children: [
                                Text(mode.icon, style: const TextStyle(fontSize: 18)),
                                const SizedBox(height: 3),
                                Text(mode.label,
                                  style: TextStyle(
                                    color: selected ? AppTheme.primary : AppTheme.mutedGrey,
                                    fontSize: 10, fontWeight: FontWeight.w600)),
                              ]),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(delegate: SliverChildListDelegate([
              const SizedBox(height: 4),

              // ══ Vitals Card ══
              _card(
                child: Column(children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Text('VITALS',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold,
                        letterSpacing: 2, color: Color(0xFF6B7280))),
                    Row(children: [
                      Container(width: 7, height: 7,
                        decoration: BoxDecoration(
                          color: esp.connected ? AppTheme.primary : AppTheme.danger,
                          shape: BoxShape.circle,
                          boxShadow: esp.connected ? [
                            BoxShadow(color: AppTheme.primary.withValues(alpha: 0.6), blurRadius: 8)
                          ] : [],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(esp.connected ? 'LIVE' : 'OFFLINE',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold,
                          color: esp.connected ? AppTheme.primary : AppTheme.danger)),
                    ]),
                  ]),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(child: _vitalItem(Icons.favorite, Colors.red, 'Heart Rate',
                      '${d.bpm}', 'BPM')),
                    Expanded(child: _vitalItem(Icons.water_drop, Colors.blue, 'Blood Oxygen',
                      '${d.spo2}', '%')),
                  ]),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(color: Color(0xFF1A1A1A), height: 1),
                  ),
                  Row(children: [
                    Expanded(child: _vitalItem(Icons.device_thermostat, Colors.orange, 'Body Temp',
                      d.temp.toStringAsFixed(1), '°C')),
                    Expanded(child: _vitalItem(Icons.accessibility_new, AppTheme.primary, 'Posture',
                      d.posture, '')),
                  ]),
                ]),
              ),
              const SizedBox(height: 12),

              // ══ Sensor + Fall ══
              Row(children: [
                Expanded(child: _card(
                  child: Column(
                    children: [
                      const Text('SENSOR CONTACT',
                        style: TextStyle(fontSize: 10, letterSpacing: 1.5, color: Color(0xFF6B7280))),
                      const SizedBox(height: 8),
                      _statusBadge(
                        d.fingerPresent ? 'YES' : 'NO',
                        d.fingerPresent ? AppTheme.success : AppTheme.danger,
                        d.fingerPresent ? Icons.check_circle : Icons.cancel,
                      ),
                    ],
                  ),
                )),
                const SizedBox(width: 12),
                Expanded(child: _card(
                  child: Column(
                    children: [
                      const Text('FALL DETECTION',
                        style: TextStyle(fontSize: 10, letterSpacing: 1.5, color: Color(0xFF6B7280))),
                      const SizedBox(height: 8),
                      _statusBadge(
                        d.fallDetected ? 'DETECTED' : 'NORMAL',
                        d.fallDetected ? AppTheme.danger : Colors.blue,
                        d.fallDetected ? Icons.warning : Icons.shield,
                      ),
                    ],
                  ),
                )),
              ]),
              const SizedBox(height: 12),

              // ══ Health Conditions (Age-Based) ══
              _card(
                child: Column(children: [
                  Row(children: [
                    const Icon(Icons.medical_services, color: AppTheme.primary, size: 16),
                    const SizedBox(width: 8),
                    const Text('HEALTH CONDITIONS',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold,
                        letterSpacing: 2, color: Color(0xFF6B7280))),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
                      ),
                      child: Text('Age: $_userAge | ${_standards.ageGroup}',
                        style: const TextStyle(color: AppTheme.primary, fontSize: 9, fontWeight: FontWeight.w600)),
                    ),
                  ]),
                  const SizedBox(height: 4),
                  // Normal ranges info
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    margin: const EdgeInsets.only(bottom: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A0A0A),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(children: [
                      const Icon(Icons.info_outline, color: AppTheme.mutedGrey, size: 13),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Normal HR: ${_standards.minHR}–${_standards.maxHR} BPM  |  SpO2: ≥${_standards.minSpO2}%  |  Temp: ${_standards.minTemp.toStringAsFixed(1)}–${_standards.maxTemp.toStringAsFixed(1)}°C',
                          style: const TextStyle(color: AppTheme.mutedGrey, fontSize: 9),
                        ),
                      ),
                    ]),
                  ),
                  _conditionRow('Heart Rate', _standards.evaluateHR(d.bpm, _activityMode)),
                  _conditionRow('SpO2 Level', _standards.evaluateSpO2(d.spo2)),
                  _conditionRow('Body Temp', _standards.evaluateTemp(d.temp)),
                  _conditionRow('Hypertension', _standards.evaluateHypertension(d.bpm, _activityMode)),
                  _conditionRow('Sleep Apnea', _standards.evaluateApnea(d.spo2, d.posture)),
                  _conditionRow('Stress / Anxiety', _standards.evaluateStress(d.bpm, d.spo2, _activityMode)),
                  _conditionRow('Fall Risk', d.fallRiskStatus),
                ]),
              ),
              const SizedBox(height: 20),
            ])),
          ),
        ],
      ),
    );
  }

  // ════════════════════ ANALYSIS TAB ════════════════════
  Widget _buildAnalysis(Esp32Service esp) {
    final history = esp.history;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Live Analysis', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text('Real-time health data graphs', style: TextStyle(color: AppTheme.mutedGrey, fontSize: 13)),
            const SizedBox(height: 20),
            _chartCard('Heart Rate (BPM)', Colors.red,
              history.map((h) => h.bpm.toDouble()).toList(), 0, 200),
            const SizedBox(height: 16),
            _chartCard('Blood Oxygen (SpO2 %)', Colors.blue,
              history.map((h) => h.spo2.toDouble()).toList(), 80, 100),
            const SizedBox(height: 16),
            _chartCard('Body Temperature (°C)', Colors.green,
              history.map((h) => h.temp).toList(), 30, 45),
          ],
        ),
      ),
    );
  }

  // ════════════════════ WIDGETS ════════════════════
  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: child,
    );
  }

  Widget _vitalItem(IconData icon, Color color, String label, String value, String unit) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Icon(icon, color: color, size: 14),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12)),
        ]),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(value, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white)),
            if (unit.isNotEmpty) ...[
              const SizedBox(width: 4),
              Text(unit, style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280), fontWeight: FontWeight.w600)),
            ],
          ],
        ),
      ],
    );
  }

  Widget _statusBadge(String text, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 13)),
      ]),
    );
  }

  Widget _conditionRow(String label, String status) {
    final color = _statusColor(status);
    final displayStatus = status.split('(').first.trim();
    final prob = status.contains('(') ? status.split('(').last.replaceAll(')', '').trim() : null;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFF1A1A1A))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500)),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: color.withValues(alpha: 0.2)),
                ),
                child: Text(displayStatus,
                  style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 11)),
              ),
              if (prob != null) ...[
                const SizedBox(height: 2),
                Text('Prob: $prob', style: const TextStyle(color: Color(0xFF6B7280), fontSize: 10)),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Color _statusColor(String status) {
    final s = status.toUpperCase();
    if (s.contains('HIGH') || s.contains('DETECTED') || s.contains('CRITICAL') || s.contains('FEVER') || s.contains('BRADYCARDIA') || s.contains('HYPOTHERMIA')) return AppTheme.danger;
    if (s.contains('ELEVATED') || s.contains('MEDIUM') || s.contains('MODERATE') || s.contains('BORDERLINE') || s.contains('MILD')) return AppTheme.warning;
    if (s.contains('LOW') || s.contains('NORMAL')) return AppTheme.success;
    if (s.contains('NO DATA') || s.contains('CALCULATING')) return AppTheme.mutedGrey;
    return Colors.blue;
  }

  Widget _chartCard(String title, Color color, List<double> data, double minY, double maxY) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: AppTheme.mutedGrey, fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          SizedBox(
            height: 120,
            child: data.isEmpty
              ? const Center(child: Text('Waiting for data...', style: TextStyle(color: Color(0xFF6B7280), fontSize: 12)))
              : LineChart(
                  LineChartData(
                    minY: minY, maxY: maxY,
                    gridData: FlGridData(show: false),
                    titlesData: FlTitlesData(show: false),
                    borderData: FlBorderData(show: false),
                    lineBarsData: [
                      LineChartBarData(
                        spots: List.generate(data.length, (i) => FlSpot(i.toDouble(), data[i])),
                        isCurved: true,
                        color: color,
                        barWidth: 2,
                        dotData: FlDotData(show: false),
                        belowBarData: BarAreaData(
                          show: true,
                          color: color.withValues(alpha: 0.1),
                        ),
                      ),
                    ],
                  ),
                ),
          ),
        ],
      ),
    );
  }

  void _showIpDialog(Esp32Service esp) {
    _ipCtrl.text = esp.esp32Ip;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Connect to ESP32', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Enter IP address or use Firebase Cloud',
              style: TextStyle(color: AppTheme.mutedGrey, fontSize: 13)),
            const SizedBox(height: 16),
            TextField(
              controller: _ipCtrl,
              style: const TextStyle(color: Colors.white),
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                hintText: '192.168.x.x',
                prefixIcon: Icon(Icons.router, color: AppTheme.mutedGrey),
              ),
            ),
            const SizedBox(height: 12),
            const Row(children: [
              Expanded(child: Divider(color: AppTheme.cardBorder)),
              Padding(padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text('OR', style: TextStyle(color: AppTheme.mutedGrey, fontSize: 12))),
              Expanded(child: Divider(color: AppTheme.cardBorder)),
            ]),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  esp.connectViaFirebase();
                  Navigator.pop(ctx);
                },
                icon: const Icon(Icons.cloud, color: Colors.orange),
                label: const Text('Firebase Cloud', style: TextStyle(color: Colors.orange)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.orange),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.mutedGrey)),
          ),
          ElevatedButton(
            onPressed: () {
              esp.setIp(_ipCtrl.text);
              Navigator.pop(ctx);
            },
            child: const Text('Connect via IP'),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// EMERGENCY ALERT DIALOG — 10s countdown, then auto-dials
// ════════════════════════════════════════════════════════════
class _EmergencyAlertDialog extends StatefulWidget {
  final List<String> alerts;
  final HealthData data;
  final VoidCallback onCall;
  final VoidCallback onDismiss;

  const _EmergencyAlertDialog({
    required this.alerts,
    required this.data,
    required this.onCall,
    required this.onDismiss,
  });

  @override
  State<_EmergencyAlertDialog> createState() => _EmergencyAlertDialogState();
}

class _EmergencyAlertDialogState extends State<_EmergencyAlertDialog> {
  int _countdown = 10;
  late final _timer = Timer.periodic(const Duration(seconds: 1), (t) {
    if (!mounted) { t.cancel(); return; }
    setState(() => _countdown--);
    if (_countdown <= 0) {
      t.cancel();
      widget.onCall();
    }
  });

  @override
  void initState() {
    super.initState();
    _timer; // start timer
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1A0A0A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppTheme.danger, width: 2),
      ),
      title: Column(children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.danger.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.warning_amber_rounded, color: AppTheme.danger, size: 40),
        ),
        const SizedBox(height: 12),
        const Text('🚨 CRITICAL HEALTH ALERT',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppTheme.danger, fontSize: 18, fontWeight: FontWeight.bold)),
      ]),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ...widget.alerts.map((a) => Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.danger.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.danger.withValues(alpha: 0.3)),
            ),
            child: Text(a, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
          )),
          const SizedBox(height: 12),
          // Countdown
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.danger.withValues(alpha: 0.4)),
            ),
            child: Column(children: [
              Text('Auto-calling emergency in',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11)),
              const SizedBox(height: 4),
              Text('$_countdown',
                style: const TextStyle(color: AppTheme.danger, fontSize: 36, fontWeight: FontWeight.bold)),
              Text('seconds',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11)),
            ]),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: widget.onDismiss,
          child: const Text('I\'m OK (Cancel)', style: TextStyle(color: AppTheme.mutedGrey, fontSize: 13)),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.danger,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          onPressed: widget.onCall,
          icon: const Icon(Icons.call, color: Colors.white, size: 18),
          label: const Text('Call Now', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}
