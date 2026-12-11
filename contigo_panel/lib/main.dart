import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'screens/login_screen.dart';
import 'screens/panel_screen.dart';
import 'services/panel_service.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (AppConfig.configured) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
    );
  }
  runApp(const PanelApp());
}

class PanelApp extends StatelessWidget {
  const PanelApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CONTIGO - Panel de operador',
      debugShowCheckedModeBanner: false,
      theme: Brand.theme,
      home: AppConfig.configured ? const _Gate() : const _SetupScreen(),
    );
  }
}

/// Solo deja pasar a usuarios con rol de operador o administrador.
class _Gate extends StatelessWidget {
  const _Gate();

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, _) {
        if (auth.currentSession == null) return const LoginScreen();
        return FutureBuilder<Map<String, dynamic>?>(
          future: PanelService.myProfile(),
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Scaffold(
                  body: Center(child: CircularProgressIndicator()));
            }
            if (!PanelService.isOperator(snap.data)) {
              return const _NoAccess();
            }
            return PanelScreen(profile: snap.data!);
          },
        );
      },
    );
  }
}

class _NoAccess extends StatelessWidget {
  const _NoAccess();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lock_outline, size: 64, color: Brand.coral),
            const SizedBox(height: 16),
            const Text('Acceso solo para operadores',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text(
                'Tu cuenta no tiene permisos para ver las alertas.\nPide que te asignen el rol de operador.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Brand.muted)),
            const SizedBox(height: 24),
            SizedBox(
              width: 220,
              child: FilledButton(
                  onPressed: () => Supabase.instance.client.auth.signOut(),
                  child: const Text('Cerrar sesion')),
            ),
          ]),
        ),
      ),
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
