
class AppConfig {
  static const supabaseUrl = 'https://dfvozfkifqpaokkrzsgu.supabase.co';
  static const supabaseAnonKey = 'sb_publishable_pm1dckdLyzbjMBW8KA3qUw_wQ_j0IGw';
  static bool get configured => supabaseAnonKey.isNotEmpty && !supabaseAnonKey.contains('PEGA_AQUI');
}
