import 'package:supabase_flutter/supabase_flutter.dart';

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

class PanelService {
  /// Perfil del usuario con sesion iniciada (incluye el rol).
  static Future<Map<String, dynamic>?> myProfile() async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) return null;
    return db.from('profiles').select().eq('id', uid).maybeSingle();
  }

  static bool isOperator(Map<String, dynamic>? p) =>
      p?['role'] == 'operator' || p?['role'] == 'admin';

  // Origenes de datos reemplazables (permite probar el panel sin conexion).
  static Stream<List<AlertModel>> Function() alertsSource = _realAlerts;
  static Future<Map<String, Map<String, dynamic>>> Function() peopleSource =
      _realPeople;
  static Future<void> Function(String id, String status) statusSink =
      _realStatus;
  static Future<void> Function(String id, String notes) notesSink = _realNotes;

  static Stream<List<AlertModel>> alertsStream() => alertsSource();
  static Future<Map<String, Map<String, dynamic>>> people() => peopleSource();
  static Future<void> setStatus(String id, String status) =>
      statusSink(id, status);
  static Future<void> setNotes(String id, String notes) => notesSink(id, notes);

  static Future<Map<String, Map<String, dynamic>>> _realPeople() async {
    final rows = await db.from('profiles').select('id,full_name,email,phone');
    return {
      for (final r in rows) r['id'] as String: Map<String, dynamic>.from(r)
    };
  }

  /// Alertas en tiempo real (Supabase Realtime), la mas reciente primero.
  static Stream<List<AlertModel>> _realAlerts() => db
      .from('alerts')
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false)
      .map((rows) => rows.map(AlertModel.new).toList());

  static Future<void> _realStatus(String id, String status) => db
      .from('alerts')
      .update({
        'attention_status': status,
        'attended_by': db.auth.currentUser!.id,
        'attended_at':
            status == 'attended' ? DateTime.now().toIso8601String() : null,
      })
      .eq('id', id);

  static Future<void> _realNotes(String id, String notes) =>
      db.from('alerts').update({'notes': notes}).eq('id', id);

  static Future<String> audioUrl(String path) =>
      db.storage.from('alert-audio').createSignedUrl(path, 600);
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
