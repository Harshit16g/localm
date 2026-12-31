import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  final SupabaseClient _supabaseClient;
  final String? _googleWebClientId = dotenv.env['GOOGLE_WEB_CLIENT_ID'];
  final String? _appRedirectUri = dotenv.env['APP_REDIRECT_URI'];

  AuthRepositoryImpl(this._supabaseClient);

  @override
  Future<AuthResponse> signInWithGoogle() async {
    final clientId = _googleWebClientId?.trim();
    if (clientId == null || clientId.isEmpty) {
      throw Exception('Google Sign-In is not configured for this build. Use Email or Guest Mode.');
    }
    try {
      final googleSignIn = GoogleSignIn(serverClientId: clientId);
      final googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        throw Exception('Google Sign-In cancelled.');
      }
      final googleAuth = await googleUser.authentication;
      final accessToken = googleAuth.accessToken;
      final idToken = googleAuth.idToken;
      if (idToken == null) throw Exception('Google Sign-In failed: missing ID token.');
      return await _supabaseClient.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );
    } on AuthException catch (e) {
      throw Exception(e.message);
    }
  }

  @override
  Future<AuthResponse> signUp({required String email, required String password}) async {
    final redirectUri = _appRedirectUri?.trim();
    try {
      return await _supabaseClient.auth.signUp(
        email: email,
        password: password,
        emailRedirectTo: (redirectUri != null && redirectUri.isNotEmpty) ? redirectUri : null,
      );
    } on AuthException catch (e) {
      throw Exception(e.message);
    }
  }

  @override
  Future<AuthResponse> signInWithEmail({required String email, required String password}) async {
    try {
      return await _supabaseClient.auth.signInWithPassword(
        email: email,
        password: password,
      );
    } on AuthException catch (e) {
      throw Exception(e.message);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      final googleSignIn = GoogleSignIn();
      await googleSignIn.signOut();
    } catch (_) {
      // Ignore Google Sign-In sign-out failures when not signed in via Google.
    }
    await _supabaseClient.auth.signOut();
  }
}
