import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'firebase_options.dart';

/// Push notifications: registers this phone, as The Gavel's, for the
/// signed-in person. What gets sent, and to which app, is decided in the
/// database (private.push). While the app is open, the same news comes up as
/// an alert in the middle of the screen (see GavelAlerts), so a notification
/// that arrives then only asks for a fresh look.
class Push {
  Push._();
  static final instance = Push._();

  /// Bumps when a notification arrives or is tapped: time to look again.
  final arrived = ValueNotifier(0);

  bool _started = false;
  String? _token;
  final _subs = <StreamSubscription<dynamic>>[];

  /// Call once signed in. Asks for permission the first time; safe to call again.
  Future<void> start() async {
    final options = firebaseOptions;
    if (_started || options == null) return;
    _started = true;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: options);
      final messaging = FirebaseMessaging.instance;
      final asked = await messaging.requestPermission();
      debugPrint('gavel push: permission ${asked.authorizationStatus.name}');
      if (asked.authorizationStatus == AuthorizationStatus.denied) return;
      _subs
        ..add(FirebaseMessaging.onMessage.listen((_) => arrived.value++))
        ..add(FirebaseMessaging.onMessageOpenedApp.listen((_) => arrived.value++))
        // The server sends to FCM registration tokens (see The Arena's push.dart).
        // ignore: deprecated_member_use
        ..add(messaging.onTokenRefresh.listen(_register));
      // An iPhone gets its address from Apple a moment after launch, and asking
      // Firebase for a token before then is an error. If Apple is slow, the
      // token still arrives through onTokenRefresh.
      if (Platform.isIOS) {
        var ready = false;
        for (var i = 0; i < 40 && !ready; i++) {
          ready = await messaging.getAPNSToken() != null;
          if (!ready) await Future<void>.delayed(const Duration(milliseconds: 500));
        }
        if (!ready) {
          debugPrint('gavel push: Apple has not given this phone its address yet');
          return;
        }
      }
      // Signed out while waiting: this phone is no longer theirs to register.
      if (!_started) return;
      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      debugPrint('gavel push: token ${token == null ? 'missing' : 'received'}');
      if (token != null && _started) await _register(token);
    } catch (e) {
      debugPrint('gavel push: $e');
      _started = false;
      await _stopListening();
    }
  }

  Future<void> _stopListening() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
  }

  /// Call just before signing out, while still signed in: this phone stops
  /// getting that person's notifications.
  Future<void> forget() async {
    final token = _token;
    _started = false;
    await _stopListening();
    _token = null;
    if (token == null) return;
    try {
      await Supabase.instance.client.rpc('unregister_push_device', params: {'token': token});
    } catch (e) {
      debugPrint('gavel push forget: $e');
    }
  }

  Future<void> _register(String token) async {
    _token = token;
    try {
      await Supabase.instance.client.rpc(
        'register_push_device',
        params: {'token': token, 'platform': Platform.isIOS ? 'ios' : 'android', 'app': 'gavel'},
      );
    } catch (e) {
      debugPrint('gavel push register: $e');
    }
  }
}
