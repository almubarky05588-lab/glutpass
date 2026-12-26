import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// الدخول عبر Apple وGoogle من نافذة النظام نفسها، ثم تسليم الرمز لـ Supabase.
/// تُرجع false إن ألغى المستخدم العملية.
class SocialAuth {
  // معرّف عام وليس سرًّا
  static const _googleIos =
      '897505460808-03t9u56m3arogsh64rc4us8mc2a2r49c.apps.googleusercontent.com';

  static GoTrueClient get _auth => Supabase.instance.client.auth;
  static String _hash(String raw) => sha256.convert(utf8.encode(raw)).toString();

  static Future<bool> apple() async {
    final raw = _auth.generateRawNonce();
    final AuthorizationCredentialAppleID c;
    try {
      c = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: _hash(raw),
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return false;
      rethrow;
    }
    final token = c.identityToken;
    if (token == null) throw const AuthException('لم يصل رمز الدخول من Apple');
    final r = await _auth.signInWithIdToken(
        provider: OAuthProvider.apple, idToken: token, nonce: raw);

    // Apple ترسل الاسم في أول دخول فقط
    final name = [c.givenName, c.familyName]
        .whereType<String>()
        .where((e) => e.trim().isNotEmpty)
        .join(' ');
    final u = r.user;
    if (name.isNotEmpty && u != null) {
      try {
        await Supabase.instance.client
            .from('profiles')
            .update({'full_name': name}).eq('id', u.id);
      } catch (_) {
        // الاسم يُعدَّل من الحساب لاحقًا
      }
    }
    return true;
  }

  static String? _gNonce;

  static Future<bool> google() async {
    final g = GoogleSignIn.instance;
    if (_gNonce == null) {
      final raw = _auth.generateRawNonce();
      await g.initialize(clientId: _googleIos, nonce: _hash(raw));
      _gNonce = raw;
    }
    final GoogleSignInAccount a;
    try {
      a = await g.authenticate(scopeHint: const ['email', 'profile']);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return false;
      rethrow;
    }
    final token = a.authentication.idToken;
    if (token == null) throw const AuthException('لم يصل رمز الدخول من Google');
    await _auth.signInWithIdToken(
        provider: OAuthProvider.google, idToken: token, nonce: _gNonce);
    return true;
  }
}
