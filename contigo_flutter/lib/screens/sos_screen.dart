import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/alert_service.dart';
import '../theme.dart';

enum _Phase { idle, location, audio, sending, done, error }

class SosScreen extends StatefulWidget {
  const SosScreen({super.key});

  @override
  State<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends State<SosScreen>
    with SingleTickerProviderStateMixin {
  static const _holdTime = Duration(seconds: 1);
  late final AnimationController _hold =
      AnimationController(vsync: this, duration: _holdTime)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) _send();
        });
  _Phase _phase = _Phase.idle;

  bool get _busy =>
      _phase == _Phase.location ||
      _phase == _Phase.audio ||
      _phase == _Phase.sending;

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    HapticFeedback.heavyImpact();
    setState(() => _phase = _Phase.location);
    try {
      await AlertService.sendAlert(
        onStep: (s) {
          if (!mounted) return;
          setState(
            () => _phase = switch (s) {
              'audio' => _Phase.audio,
              'sending' => _Phase.sending,
              _ => _Phase.location,
            },
          );
        },
      );
      if (mounted) setState(() => _phase = _Phase.done);
    } catch (_) {
      if (mounted) setState(() => _phase = _Phase.error);
    }
    _hold.reset();
  }

  String get _message => switch (_phase) {
    _Phase.idle => 'Manten presionado el boton 1 segundo',
    _Phase.location => 'Obteniendo tu ubicacion...',
    _Phase.audio => 'Grabando audio (8 s)...',
    _Phase.sending => 'Enviando alerta...',
    _Phase.done => 'Alerta enviada. Tus contactos y el operador la reciben.',
    _Phase.error => 'No se pudo enviar. Revisa tu conexion e intenta de nuevo.',
  };

  @override
  Widget build(BuildContext context) {
    final done = _phase == _Phase.done;
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.15),
          radius: 1.0,
          colors: [Color(0xFF2A0A4D), Brand.bg],
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '¿Necesitas ayuda?',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Brand.text,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Manten presionado el boton para avisar.',
                style: TextStyle(color: Brand.muted),
              ),
              const SizedBox(height: 32),
              Listener(
                onPointerDown: (_) {
                  if (!_busy) {
                    setState(() => _phase = _Phase.idle);
                    _hold.forward();
                  }
                },
                onPointerUp: (_) {
                  if (_hold.status != AnimationStatus.completed && !_busy) {
                    _hold.reverse();
                  }
                },
                onPointerCancel: (_) {
                  if (!_busy) _hold.reverse();
                },
                child: AnimatedBuilder(
                  animation: _hold,
                  builder: (context, _) => SizedBox(
                    width: 270,
                    height: 270,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 270,
                          height: 270,
                          child: CircularProgressIndicator(
                            value: _busy ? null : _hold.value,
                            strokeWidth: 10,
                            color: Brand.coral,
                            backgroundColor: Brand.purple.withValues(
                              alpha: .25,
                            ),
                          ),
                        ),
                        Container(
                          width: 220 - 12 * _hold.value,
                          height: 220 - 12 * _hold.value,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: done
                                  ? const [Color(0xFF6BFFB5), Brand.green]
                                  : const [
                                      Brand.coral,
                                      Brand.magenta,
                                      Brand.purple,
                                    ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: (done ? Brand.green : Brand.magenta)
                                    .withValues(alpha: .45),
                                blurRadius: 36,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: _busy
                              ? const CircularProgressIndicator(
                                  color: Colors.white,
                                )
                              : Icon(
                                  done ? Icons.check : Icons.sos,
                                  size: 88,
                                  color: Colors.white,
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              Text(
                _message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: _phase == _Phase.idle
                      ? FontWeight.w400
                      : FontWeight.w700,
                  color: _phase == _Phase.error
                      ? Brand.coral
                      : _phase == _Phase.idle
                      ? Brand.muted
                      : Brand.text,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Se enviara tu ubicacion, un audio corto y tus contactos de confianza.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Brand.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
