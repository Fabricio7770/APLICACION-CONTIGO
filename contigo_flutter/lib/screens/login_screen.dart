import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _name = TextEditingController();
  bool _register = false;
  bool _busy = false;

  Future<void> _submit() async {
    setState(() => _busy = true);
    final auth = Supabase.instance.client.auth;
    try {
      if (_register) {
        final res = await auth.signUp(
          email: _email.text.trim(),
          password: _pass.text,
          data: {'full_name': _name.text.trim()},
        );
        if (res.session == null) _msg('Revisa tu correo para confirmar la cuenta.');
      } else {
        await auth.signInWithPassword(
            email: _email.text.trim(), password: _pass.text);
      }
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
          gradient: LinearGradient(
            colors: [Brand.deepPurple, Brand.bg],
            begin: Alignment.topCenter,
            end: Alignment.center,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(children: [
                  Container(
                    width: 92,
                    height: 92,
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
                    child: const Icon(Icons.favorite, size: 46, color: Colors.white),
                  ),
                  const SizedBox(height: 18),
                  const Text('CONTIGO',
                      style: TextStyle(
                          fontSize: 38,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 6,
                          color: Brand.text)),
                  const SizedBox(height: 6),
                  const Text('Tu alerta de ayuda, siempre a un toque',
                      style: TextStyle(color: Brand.muted)),
                  const SizedBox(height: 30),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(children: [
                        if (_register) ...[
                          TextField(
                              controller: _name,
                              decoration:
                                  const InputDecoration(labelText: 'Nombre completo')),
                          const SizedBox(height: 12),
                        ],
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
                          child: Text(_busy
                              ? 'Espera...'
                              : _register
                                  ? 'Crear cuenta'
                                  : 'Iniciar sesion'),
                        ),
                        TextButton(
                          onPressed: () => setState(() => _register = !_register),
                          child: Text(_register
                              ? 'Ya tengo cuenta'
                              : 'Crear una cuenta nueva'),
                        ),
                      ]),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
