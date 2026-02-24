import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../theme/app_theme.dart';

class LocationScreen extends StatefulWidget {
  const LocationScreen({super.key});
  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen> {
  Position? _position;
  bool _loading = true;
  bool _tracking = false;
  String _error = '';
  StreamSubscription<Position>? _posStream;
  final List<Map<String, double>> _trail = [];
  double _totalDistance = 0;

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  Future<void> _initLocation() async {
    setState(() { _loading = true; _error = ''; });

    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      setState(() { _loading = false; _error = 'Location services are disabled. Please enable GPS.'; });
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        setState(() { _loading = false; _error = 'Location permission denied.'; });
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      setState(() { _loading = false; _error = 'Location permission permanently denied. Please enable in Settings.'; });
      return;
    }

    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      setState(() { _position = pos; _loading = false; });
      _saveLocation(pos);
    } catch (e) {
      setState(() { _loading = false; _error = 'Could not get location: $e'; });
    }
  }

  void _startTracking() {
    setState(() { _tracking = true; _trail.clear(); _totalDistance = 0; });

    const settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 5, // Update every 5 meters
    );

    _posStream = Geolocator.getPositionStream(locationSettings: settings).listen(
      (pos) {
        if (_position != null) {
          final dist = Geolocator.distanceBetween(
            _position!.latitude, _position!.longitude,
            pos.latitude, pos.longitude,
          );
          _totalDistance += dist;
        }
        setState(() {
          _position = pos;
          _trail.add({'lat': pos.latitude, 'lng': pos.longitude});
        });
        _saveLocation(pos);
      },
      onError: (e) {
        debugPrint('GPS Error: $e');
      },
    );
  }

  void _stopTracking() {
    _posStream?.cancel();
    setState(() => _tracking = false);
  }

  Future<void> _saveLocation(Position pos) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'lastLocation': {
          'latitude': pos.latitude,
          'longitude': pos.longitude,
          'speed': pos.speed,
          'altitude': pos.altitude,
          'timestamp': FieldValue.serverTimestamp(),
        },
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  @override
  void dispose() {
    _posStream?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.location_on, color: Colors.blue, size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('GPS Tracking', style: TextStyle(
                        color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                      Text('Real-time location', style: TextStyle(
                        color: AppTheme.mutedGrey, fontSize: 12)),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 20),

              if (_loading)
                const Center(child: Column(
                  children: [
                    SizedBox(height: 40),
                    CircularProgressIndicator(color: AppTheme.primary),
                    SizedBox(height: 16),
                    Text('Getting GPS location...', style: TextStyle(color: AppTheme.mutedGrey)),
                  ],
                ))
              else if (_error.isNotEmpty)
                _buildErrorCard()
              else ...[
                // Map placeholder with coordinates
                _buildMapCard(),
                const SizedBox(height: 16),

                // Coordinates card
                _buildCoordinatesCard(),
                const SizedBox(height: 16),

                // Speed & Altitude
                Row(children: [
                  Expanded(child: _buildStatCard('Speed', '${((_position?.speed ?? 0) * 3.6).toStringAsFixed(1)} km/h', Icons.speed, Colors.orange)),
                  const SizedBox(width: 12),
                  Expanded(child: _buildStatCard('Altitude', '${(_position?.altitude ?? 0).toStringAsFixed(0)} m', Icons.terrain, Colors.green)),
                ]),
                const SizedBox(height: 12),

                Row(children: [
                  Expanded(child: _buildStatCard('Accuracy', '±${(_position?.accuracy ?? 0).toStringAsFixed(0)} m', Icons.gps_fixed, Colors.cyan)),
                  const SizedBox(width: 12),
                  Expanded(child: _buildStatCard('Distance', '${(_totalDistance / 1000).toStringAsFixed(2)} km', Icons.route, Colors.purple)),
                ]),

                const SizedBox(height: 20),

                // Track button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _tracking ? _stopTracking : _startTracking,
                    icon: Icon(_tracking ? Icons.stop : Icons.play_arrow),
                    label: Text(_tracking ? 'Stop Tracking' : 'Start Live Tracking'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _tracking ? AppTheme.danger : AppTheme.primary,
                      foregroundColor: _tracking ? Colors.white : Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // Refresh button
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _initLocation,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh Location'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.primary,
                      side: const BorderSide(color: AppTheme.primary),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),

                if (_trail.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  _buildTrailCard(),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      margin: const EdgeInsets.only(top: 20),
      decoration: BoxDecoration(
        color: AppTheme.danger.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.danger.withValues(alpha: 0.3)),
      ),
      child: Column(children: [
        const Icon(Icons.location_off, color: AppTheme.danger, size: 40),
        const SizedBox(height: 12),
        Text(_error, style: const TextStyle(color: Colors.white, fontSize: 14), textAlign: TextAlign.center),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: () => Geolocator.openLocationSettings(),
          child: const Text('Open Settings'),
        ),
      ]),
    );
  }

  Widget _buildMapCard() {
    return Container(
      width: double.infinity,
      height: 200,
      decoration: BoxDecoration(
        color: const Color(0xFF1a1a2e),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Stack(
        children: [
          // Grid background
          CustomPaint(size: const Size(double.infinity, 200), painter: _GridPainter()),
          // Center pin
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.blue, width: 2),
                  ),
                  child: const Icon(Icons.person_pin_circle, color: Colors.blue, size: 32),
                ),
                const SizedBox(height: 8),
                if (_tracking)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.green),
                    ),
                    child: const Text('LIVE', style: TextStyle(color: Colors.green, fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
              ],
            ),
          ),
          // Lat/Lng overlay
          Positioned(
            bottom: 8, left: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${_position?.latitude.toStringAsFixed(4)}, ${_position?.longitude.toStringAsFixed(4)}',
                style: const TextStyle(color: Colors.white70, fontSize: 11, fontFamily: 'monospace'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoordinatesCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Coordinates', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 12),
          _coordRow('Latitude', _position?.latitude.toStringAsFixed(6) ?? '--', Icons.north),
          const SizedBox(height: 8),
          _coordRow('Longitude', _position?.longitude.toStringAsFixed(6) ?? '--', Icons.east),
        ],
      ),
    );
  }

  Widget _coordRow(String label, String value, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: AppTheme.primary, size: 18),
        const SizedBox(width: 8),
        Text('$label: ', style: const TextStyle(color: AppTheme.mutedGrey, fontSize: 13)),
        const Spacer(),
        Text(value, style: const TextStyle(color: Colors.white, fontFamily: 'monospace', fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: AppTheme.mutedGrey, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _buildTrailCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.timeline, color: Colors.purple, size: 18),
              const SizedBox(width: 8),
              const Text('Trail Points', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              const Spacer(),
              Text('${_trail.length} pts', style: const TextStyle(color: AppTheme.mutedGrey, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 100,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _trail.length,
              itemBuilder: (ctx, i) => Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.purple.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.purple.withValues(alpha: 0.2)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('#${i + 1}', style: const TextStyle(color: Colors.purple, fontSize: 11, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text('${_trail[i]['lat']!.toStringAsFixed(4)}', style: const TextStyle(color: Colors.white70, fontSize: 10, fontFamily: 'monospace')),
                    Text('${_trail[i]['lng']!.toStringAsFixed(4)}', style: const TextStyle(color: Colors.white70, fontSize: 10, fontFamily: 'monospace')),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 0.5;
    for (double x = 0; x < size.width; x += 20) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += 20) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
