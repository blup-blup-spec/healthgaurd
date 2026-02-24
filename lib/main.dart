import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'theme/app_theme.dart';
import 'services/esp32_service.dart';
import 'screens/login_screen.dart';
import 'screens/dashboard_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const HealthGuardApp());
}

class HealthGuardApp extends StatelessWidget {
  const HealthGuardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => Esp32Service(),
      child: MaterialApp(
        title: 'HealthGuard',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: FirebaseAuth.instance.currentUser != null
            ? const DashboardScreen()
            : const LoginScreen(),
      ),
    );
  }
}
