import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/alert_service.dart';
import '../theme.dart';

/// Perfil de la usuaria e historial de sus alertas.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  late Future<List<AlertModel>> _alerts = AlertService.myAlerts();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    AlertService.myProfile().then((p) {
      if (!mounted || p == null) return;
      _name.text = (p['full_name'] ?? '') as String;
      _phone.text = (p['phone'] ?? '') as String;
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await AlertService.updateProfile(_name.text.trim(), _phone.text.trim());
      _msg('Perfil guardado.');
    } catch (_) {
      _msg('No se pudo guardar.');
    }
    if (mounted) setState(() => _saving = false);
  }

  void _msg(String m) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    }
  }

  static const _labels = {
    'active': 'Enviada',
    'in_progress': 'En atencion',
    'attended': 'Atendida',
  };

  @override
  Widget build(BuildContext context) {
    final email = Supabase.instance.client.auth.currentUser?.email ?? '';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const CircleAvatar(
                  radius: 34,
                  backgroundColor: Brand.purple,
                  child: Icon(Icons.person, size: 40, color: Colors.white),
                ),
                const SizedBox(height: 8),
                Text(email, style: const TextStyle(color: Brand.muted)),
                const SizedBox(height: 14),
                TextField(
                  controller: _name,
                  decoration: const InputDecoration(
                    labelText: 'Nombre completo',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Telefono'),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Guardando...' : 'Guardar perfil'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Mis alertas',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(
              onPressed: () =>
                  setState(() => _alerts = AlertService.myAlerts()),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        FutureBuilder<List<AlertModel>>(
          future: _alerts,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final items = snap.data ?? [];
            if (items.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: Text('Aun no has enviado alertas.'),
              );
            }
            return Column(
              children: [
                for (final a in items)
                  Card(
                    child: ListTile(
                      leading: Icon(
                        a.status == 'attended'
                            ? Icons.check_circle
                            : Icons.notifications_active,
                        color: a.status == 'attended'
                            ? Colors.green
                            : Brand.magenta,
                      ),
                      title: Text(fmtDate(a.createdAt)),
                      subtitle: Text(_labels[a.status] ?? a.status),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
