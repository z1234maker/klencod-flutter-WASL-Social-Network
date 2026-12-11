/// Build-time configuration. Values come from `--dart-define`; nothing secret
/// is stored in source. Only the Supabase *anon* key belongs in the app —
/// never the service-role key.
class Env {
  const Env._();

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
