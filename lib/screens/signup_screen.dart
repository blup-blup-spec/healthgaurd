import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'dashboard_screen.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});
  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _auth = AuthService();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _agreed = false;
  bool _loading = false;
  String? _error;

  Future<void> _signUp() async {
    if (_nameCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Please enter your name');
      return;
    }
    final age = int.tryParse(_ageCtrl.text.trim());
    if (age == null || age < 1 || age > 120) {
      setState(() => _error = 'Please enter a valid age (1–120)');
      return;
    }
    if (_passCtrl.text != _confirmCtrl.text) {
      setState(() => _error = 'Passwords do not match');
      return;
    }
    if (_passCtrl.text.length < 8) {
      setState(() => _error = 'Password must be at least 8 characters');
      return;
    }
    if (!_agreed) {
      setState(() => _error = 'Please agree to Terms of Service');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      await _auth.signUp(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text,
        displayName: _nameCtrl.text.trim(),
      );
      // Save age & name to Firestore
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        await FirebaseFirestore.instance.collection('users').doc(uid).set({
          'name': _nameCtrl.text.trim(),
          'email': _emailCtrl.text.trim(),
          'age': age,
          'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      if (mounted) {
        Navigator.pushReplacement(context,
          MaterialPageRoute(builder: (_) => const DashboardScreen()));
      }
    } catch (e) {
      setState(() => _error = e.toString().replaceAll(RegExp(r'\[.*?\]'), '').trim());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Create Account',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 6),
              const Text('Start your health monitoring journey today.',
                style: TextStyle(fontSize: 14, color: AppTheme.mutedGrey)),
              const SizedBox(height: 32),

              _buildLabel('Full Name'),
              const SizedBox(height: 6),
              TextField(
                controller: _nameCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.person_outline, color: AppTheme.mutedGrey, size: 20),
                  hintText: 'John Doe',
                ),
              ),
              const SizedBox(height: 20),

              _buildLabel('Email Address'),
              const SizedBox(height: 6),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.email_outlined, color: AppTheme.mutedGrey, size: 20),
                  hintText: 'john@example.com',
                ),
              ),
              const SizedBox(height: 20),

              _buildLabel('Your Age'),
              const SizedBox(height: 6),
              TextField(
                controller: _ageCtrl,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.cake_outlined, color: AppTheme.mutedGrey, size: 20),
                  hintText: 'e.g. 25',
                  helperText: 'Used to set personalized health thresholds',
                  helperStyle: TextStyle(color: AppTheme.mutedGrey, fontSize: 11),
                ),
              ),
              const SizedBox(height: 20),

              _buildLabel('Password'),
              const SizedBox(height: 6),
              TextField(
                controller: _passCtrl,
                obscureText: true,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.lock_outline, color: AppTheme.mutedGrey, size: 20),
                  hintText: '••••••••',
                ),
              ),
              if (_passCtrl.text.length >= 8) ...[
                const SizedBox(height: 4),
                const Row(children: [
                  Icon(Icons.check_circle, color: AppTheme.success, size: 16),
                  SizedBox(width: 6),
                  Text('At least 8 characters', style: TextStyle(color: AppTheme.success, fontSize: 12)),
                ]),
              ],
              const SizedBox(height: 20),

              _buildLabel('Confirm Password'),
              const SizedBox(height: 6),
              TextField(
                controller: _confirmCtrl,
                obscureText: true,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.lock_outline, color: AppTheme.mutedGrey, size: 20),
                  hintText: '••••••••',
                ),
              ),
              const SizedBox(height: 16),

              // ── Terms checkbox ──
              Row(
                children: [
                  SizedBox(
                    width: 22, height: 22,
                    child: Checkbox(
                      value: _agreed,
                      onChanged: (v) => setState(() => _agreed = v ?? false),
                      activeColor: AppTheme.primary,
                      side: const BorderSide(color: AppTheme.mutedGrey),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text.rich(TextSpan(
                      text: 'I agree to the ',
                      style: const TextStyle(color: AppTheme.mutedGrey, fontSize: 13),
                      children: [
                        TextSpan(text: 'Terms of Service',
                          style: TextStyle(color: AppTheme.primary)),
                        const TextSpan(text: ' and '),
                        TextSpan(text: 'Privacy Policy',
                          style: TextStyle(color: AppTheme.primary)),
                      ],
                    )),
                  ),
                ],
              ),

              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: AppTheme.danger, fontSize: 13)),
              ],

              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _signUp,
                  child: _loading
                    ? const SizedBox(width: 20, height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                    : const Text('Create Account'),
                ),
              ),

              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Already have an account? ',
                    style: TextStyle(color: AppTheme.mutedGrey, fontSize: 13)),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: const Text('Log in',
                      style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                ],
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(text,
      style: const TextStyle(color: AppTheme.textGrey, fontSize: 13, fontWeight: FontWeight.w500));
  }
}
