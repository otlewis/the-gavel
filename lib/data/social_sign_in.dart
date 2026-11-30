import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';

/// Sign in with Google (iOS and Android) or Apple (iOS). Each signs in to
/// Supabase with the provider's ID token, so it's the same account in The
/// Arena and The Gavel, and a Google account with the same email as an
/// existing one joins it. A new account has no birth date: the age gate in
/// main.dart asks for one next, then asks for a name if it has none (Apple).
abstract final class SocialSignIn {
  static bool get appleOffered => Platform.isIOS;

  static GoTrueClient get _auth => Supabase.instance.client.auth;
  static Future<void>? _googleReady;

  /// Returns false if the person closed the sign-in sheet.
  static Future<bool> google() async {
    final g = GoogleSignIn.instance;
    await (_googleReady ??= g.initialize(
      clientId: Platform.isIOS ? googleIosClientId : null,
      serverClientId: googleWebClientId,
    ));
    final GoogleSignInAccount account;
    try {
      account = await g.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return false;
      rethrow;
    }
    final idToken = account.authentication.idToken;
    if (idToken == null) throw const AuthException("Google didn't send a sign-in token. Try again.");
    await _auth.signInWithIdToken(provider: OAuthProvider.google, idToken: idToken);
    return true;
  }

  /// Returns false if the person closed the sign-in sheet.
  static Future<bool> apple() async {
    final raw = _nonce();
    final AuthorizationCredentialAppleID credential;
    try {
      credential = await SignInWithApple.getAppleIDCredential(
        scopes: [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName],
        nonce: sha256.convert(utf8.encode(raw)).toString(),
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return false;
      rethrow;
    }
    final idToken = credential.identityToken;
    if (idToken == null) throw const AuthException("Apple didn't send a sign-in token. Try again.");
    await _auth.signInWithIdToken(provider: OAuthProvider.apple, idToken: idToken, nonce: raw);
    return true;
  }

  static String _nonce() {
    final r = Random.secure();
    return base64Url.encode(List<int>.generate(32, (_) => r.nextInt(256)));
  }
}
