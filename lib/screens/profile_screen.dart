import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/esp32_service.dart';
import '../theme/app_theme.dart';
import 'login_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final esp = Provider.of<Esp32Service>(context);
    final auth = AuthService();

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 20),
            // ── Avatar ──
            Stack(
              children: [
                CircleAvatar(
                  radius: 52,
                  backgroundColor: AppTheme.primary.withValues(alpha: 0.2),
                  child: user?.photoURL != null
                    ? ClipOval(child: Image.network(user!.photoURL!, width: 100, height: 100, fit: BoxFit.cover))
                    : const Icon(Icons.person, size: 50, color: AppTheme.primary),
                ),
                Positioned(
                  bottom: 0, right: 0,
                  child: Container(
                    width: 32, height: 32,
                    decoration: BoxDecoration(
                      color: AppTheme.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.background, width: 3),
                    ),
                    child: const Icon(Icons.edit, size: 14, color: Colors.black),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(user?.displayName ?? 'HealthGuard User',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text('Premium Member', style: TextStyle(color: AppTheme.mutedGrey, fontSize: 14)),

            const SizedBox(height: 32),
            // ── Account Section ──
            _sectionHeader('ACCOUNT'),
            const SizedBox(height: 8),
            _settingsCard([
              _settingsTile(Icons.person, 'Personal Info', null, () {}),
              _settingsTile(Icons.history, 'Health History', null, () {}),
            ]),

            const SizedBox(height: 24),
            _sectionHeader('PREFERENCES'),
            const SizedBox(height: 8),
            _settingsCard([
              _settingsTile(Icons.notifications, 'Notification Settings', null, () {}),
              _settingsTile(Icons.lock, 'Security', null, () {}),
              _settingsTile(Icons.devices, 'Connected Devices',
                esp.connected ? '1 Active' : '0 Active', () {}),
            ]),

            const SizedBox(height: 24),
            _sectionHeader('SUPPORT'),
            const SizedBox(height: 8),
            _settingsCard([
              _settingsTile(Icons.help, 'Help & Support', null, () {}),
              _settingsTile(Icons.info, 'About', 'v1.0.0', () {}),
            ]),

            const SizedBox(height: 24),
            // ── Logout ──
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await auth.logout();
                  if (context.mounted) {
                    Navigator.pushAndRemoveUntil(context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                      (route) => false);
                  }
                },
                icon: const Icon(Icons.logout, color: AppTheme.danger),
                label: const Text('Log Out', style: TextStyle(color: AppTheme.danger)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppTheme.danger),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String text) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(text,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold,
          letterSpacing: 2, color: AppTheme.primary)),
    );
  }

  Widget _settingsCard(List<Widget> tiles) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Column(children: tiles),
    );
  }

  Widget _settingsTile(IconData icon, String title, String? trailing, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: 36, height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFF1F1F1F),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppTheme.mutedGrey, size: 20),
        ),
        title: Text(title, style: const TextStyle(color: Colors.white, fontSize: 15)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (trailing != null)
              Text(trailing, style: const TextStyle(color: AppTheme.primary, fontSize: 13)),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, color: AppTheme.mutedGrey, size: 20),
          ],
        ),
      ),
    );
  }
}
