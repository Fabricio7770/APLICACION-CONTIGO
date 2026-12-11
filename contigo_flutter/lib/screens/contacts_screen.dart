import 'package:flutter/material.dart';

import '../services/alert_service.dart';
import '../theme.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  late Future<List<Map<String, dynamic>>> _future = AlertService.contacts();

  void _reload() => setState(() => _future = AlertService.contacts());

  Future<void> _add() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final rel = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Nuevo contacto de confianza'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Telefono'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: rel,
              decoration: const InputDecoration(
                labelText: 'Parentesco (opcional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(100, 44)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (ok == true &&
        name.text.trim().isNotEmpty &&
        phone.text.trim().length >= 5) {
      await AlertService.addContact(
        name.text.trim(),
        phone.text.trim(),
        rel.text.trim().isEmpty ? null : rel.text.trim(),
      );
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Brand.magenta,
        foregroundColor: Colors.white,
        onPressed: _add,
        icon: const Icon(Icons.person_add),
        label: const Text('Agregar'),
      ),
      body: FutureBuilder(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snap.data ?? [];
          if (items.isEmpty) {
            return const Center(
              child: Text('Aun no tienes contactos de confianza.'),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              for (final c in items)
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Brand.purple,
                      child: Icon(Icons.person, color: Colors.white),
                    ),
                    title: Text(c['name'] as String),
                    subtitle: Text(
                      '${c['phone']}${c['relationship'] != null ? ' - ${c['relationship']}' : ''}',
                    ),
                    trailing: IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Brand.coral,
                      ),
                      onPressed: () async {
                        await AlertService.deleteContact(c['id'] as String);
                        _reload();
                      },
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
