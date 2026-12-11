import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/networking/supabase_providers.dart';

enum SignUpResult { signedIn, needsEmailConfirmation }

class AuthRepository {
  AuthRepository(this._client);
  final SupabaseClient? _client;

  SupabaseClient get _c {
    final c = _client;
    if (c == null) throw StateError('Supabase is not configured');
    return c;
  }

  Session? get currentSession => _client?.auth.currentSession;
  Stream<AuthState> get authChanges =>
      _client?.auth.onAuthStateChange ?? const Stream.empty();

  Future<void> signIn(String email, String password) =>
      _c.auth.signInWithPassword(email: email.trim(), password: password);

  Future<SignUpResult> signUp(String email, String password) async {
    final res = await _c.auth.signUp(email: email.trim(), password: password);
    return res.session == null
        ? SignUpResult.needsEmailConfirmation
        : SignUpResult.signedIn;
  }

  Future<void> signOut() => _c.auth.signOut();

  /// Reads the signed-in user's own profile (protected by RLS).
  Future<Map<String, dynamic>?> myProfile() async {
    final uid = _c.auth.currentUser?.id;
    if (uid == null) return null;
    return _c.from('profiles').select('id, username, display_name').eq('id', uid).maybeSingle();
  }
}

final authRepositoryProvider =
    Provider<AuthRepository>((ref) => AuthRepository(ref.watch(supabaseClientProvider)));

final myProfileProvider = FutureProvider.autoDispose<Map<String, dynamic>?>(
    (ref) => ref.watch(authRepositoryProvider).myProfile());
