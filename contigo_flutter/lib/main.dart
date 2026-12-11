import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (AppConfig.configured) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
    );
  }
  runApp(const ContigoApp());
}

class ContigoApp extends StatelessWidget {
  const ContigoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CONTIGO',
      debugShowCheckedModeBanner: false,
      theme: Brand.theme,
      home: AppConfig.configured ? const AuthGate() : const _SetupScreen(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, _) =>
          auth.currentSession == null ? const LoginScreen() : const HomeScreen(),
    );
  }
}

class _SetupScreen extends StatelessWidget {
  const _SetupScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Padding(
        padding: EdgeInsets.all(32),
        child: Center(
          child: Text(
            'Falta configurar la conexion con Supabase.\n'
            'Abre lib/config.dart y pega la clave publica (anon) en supabaseAnonKey.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Brand.muted),
          ),
        ),
      ),
    );
  }
}
