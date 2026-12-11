import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';

/// Inicio de sesion del panel de operador.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false;

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.auth.signInWithPassword(
          email: _email.text.trim(), password: _pass.text);
    } on AuthException catch (e) {
      _msg(e.message);
    } catch (_) {
      _msg('No se pudo conectar. Intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _msg(String m) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.6, -0.8),
            radius: 1.4,
            colors: [Color(0xFF3A0F6B), Brand.bg],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                        colors: [Brand.coral, Brand.magenta, Brand.purple]),
                    boxShadow: [
                      BoxShadow(
                          color: Brand.magenta.withValues(alpha: .5),
                          blurRadius: 34,
                          spreadRadius: 2),
                    ],
                  ),
                  child:
                      const Icon(Icons.shield, size: 42, color: Colors.white),
                ),
                const SizedBox(height: 18),
                const Text('CONTIGO',
                    style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 6,
                        color: Brand.text)),
                const Text('PANEL DE OPERADOR',
                    style: TextStyle(
                        color: Brand.magenta,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 3,
                        fontSize: 12)),
                const SizedBox(height: 28),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(children: [
                      TextField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                              labelText: 'Correo electronico')),
                      const SizedBox(height: 12),
                      TextField(
                          controller: _pass,
                          obscureText: true,
                          onSubmitted: (_) => _submit(),
                          decoration:
                              const InputDecoration(labelText: 'Contrasena')),
                      const SizedBox(height: 20),
                      FilledButton(
                          onPressed: _busy ? null : _submit,
                          child: Text(_busy ? 'Espera...' : 'Ingresar')),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
