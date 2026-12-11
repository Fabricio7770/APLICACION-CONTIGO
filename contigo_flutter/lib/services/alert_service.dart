import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

SupabaseClient get db => Supabase.instance.client;

class AlertModel {
  AlertModel(this.json);
  final Map<String, dynamic> json;
  String get id => json['id'] as String;
  String get userId => json['user_id'] as String;
  String get status => (json['attention_status'] ?? 'active') as String;
  double? get lat => (json['latitude'] as num?)?.toDouble();
  double? get lng => (json['longitude'] as num?)?.toDouble();
  bool get hasPosition => lat != null && lng != null;
  String? get audioPath => json['audio_path'] as String?;
  String get notes => (json['notes'] ?? '') as String;
  DateTime get createdAt =>
      DateTime.parse(json['created_at'] as String).toLocal();
  List get contacts => (json['contacts'] as List?) ?? const [];
}

class AlertService {
    // ---------------- Perfil ----------------
  static Future<Map<String, dynamic>?> myProfile() async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) return null;
    return db.from('profiles').select().eq('id', uid).maybeSingle();
  }

  static Future<void> updateProfile(String name, String phone) => db
      .from('profiles')
      .update({'full_name': name, 'phone': phone})
      .eq('id', db.auth.currentUser!.id);

  // ---------------- Emergencia ----------------
  static Future<Position?> _position() async {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      return null;
    }
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      ).timeout(const Duration(seconds: 8));
    } catch (_) {
      return Geolocator.getLastKnownPosition();
    }
  }

  /// Graba un fragmento corto de audio. Devuelve la ruta del archivo o null.
  static Future<String?> _recordAudio({int seconds = 8}) async {
    final rec = AudioRecorder();
    try {
      if (!await rec.hasPermission()) return null;
      final dir = await getTemporaryDirectory();
      final path = '${dir.path}/${const Uuid().v4()}.m4a';
      await rec.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: path,
      );
      await Future.delayed(Duration(seconds: seconds));
      return await rec.stop();
    } catch (_) {
      return null;
    } finally {
      await rec.dispose();
    }
  }

  /// Activa la emergencia: ubicacion + audio + registro en Supabase.
  /// [onStep] informa el avance: 'location', 'audio', 'sending'.
  static Future<void> sendAlert({void Function(String step)? onStep}) async {
    final uid = db.auth.currentUser!.id;
    onStep?.call('location');
    final pos = await _position();
    final contacts = await db
        .from('contacts')
        .select('name,phone')
        .eq('user_id', uid);

    onStep?.call('audio');
    String? audioPath;
    final file = await _recordAudio();

    onStep?.call('sending');
    if (file != null) {
      try {
        audioPath = '$uid/${const Uuid().v4()}.m4a';
        await db.storage
            .from('alert-audio')
            .upload(
              audioPath,
              File(file),
              fileOptions: const FileOptions(contentType: 'audio/mp4'),
            );
      } catch (_) {
        audioPath = null; // la alerta se envia igual, sin audio
      }
    }

    await db.from('alerts').insert({
      'user_id': uid,
      'latitude': pos?.latitude,
      'longitude': pos?.longitude,
      'contacts': contacts,
      'audio_path': audioPath,
    });
  }

  static Future<List<AlertModel>> myAlerts() async {
    final rows = await db
        .from('alerts')
        .select()
        .eq('user_id', db.auth.currentUser!.id)
        .order('created_at', ascending: false)
        .limit(30);
    return rows.map<AlertModel>(AlertModel.new).toList();
  }

  // ---------------- Contactos ----------------
  static Future<List<Map<String, dynamic>>> contacts() async {
    final rows = await db.from('contacts').select().order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<void> addContact(String name, String phone, String? rel) =>
      db.from('contacts').insert({
        'user_id': db.auth.currentUser!.id,
        'name': name,
        'phone': phone,
        'relationship': rel,
      });

  static Future<void> deleteContact(String id) =>
      db.from('contacts').delete().eq('id', id);
}

String timeAgo(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inSeconds < 60) return 'hace instantes';
  if (d.inMinutes < 60) return 'hace ${d.inMinutes} min';
  if (d.inHours < 24) return 'hace ${d.inHours} h';
  return 'hace ${d.inDays} d';
}

String fmtDate(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(t.day)}/${two(t.month)}/${t.year}  ${two(t.hour)}:${two(t.minute)}';
}
