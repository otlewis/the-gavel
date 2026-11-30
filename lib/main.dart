import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'data/debates.dart';
import 'data/people.dart';
import 'data/profiles.dart';
import 'data/safety.dart';
import 'screens/auth_screen.dart';
import 'screens/birth_date_screen.dart';
import 'screens/home_shell.dart';
import 'theme.dart';
import 'widgets/paper.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
  await Supabase.initialize(url: supabaseUrl, publishableKey: supabasePublishableKey);
  runApp(const GavelApp());
}

class GavelApp extends StatelessWidget {
  const GavelApp({super.key});

  @override
  Widget build(BuildContext context) =>
      MaterialApp(title: 'The Gavel', debugShowCheckedModeBanner: false, theme: gavelTheme(), home: const _AuthGate());
}

/// The app while signed in, the sign-in screen otherwise.
class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) => StreamBuilder<AuthState>(
    stream: Supabase.instance.client.auth.onAuthStateChange,
    builder: (context, _) {
      final session = Supabase.instance.client.auth.currentSession;
      if (session == null) {
        Profiles.instance.forgetAll();
        Debates.instance.unwatch();
        return const AuthScreen();
      }
      return _AgeGate(key: ValueKey(session.user.id));
    },
  );
}

/// Signed in: the app, once there's a birth date on file (the Arena's rule,
/// since the accounts are shared). Without one, the birth date screen; if the
/// server can't be reached, a retry.
class _AgeGate extends StatefulWidget {
  const _AgeGate({super.key});

  @override
  State<_AgeGate> createState() => _AgeGateState();
}

class _AgeGateState extends State<_AgeGate> {
  late Future<String?> _age = _load();

  Future<String?> _load() async {
    final group = await Safety.instance.load();
    // The roles ticked while signing up, saved now that there's a session.
    final wanted = AuthScreen.takePendingRoles();
    for (final role in wanted) {
      await People.instance.setRole(role, true).catchError((Object e) => debugPrint('pending role: $e'));
    }
    return group;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _age,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const Scaffold(
          body: Paper(
            child: Center(child: CircularProgressIndicator(color: P.accent, strokeWidth: 2)),
          ),
        );
      }
      if (snap.hasError) {
        return Scaffold(
          body: Paper(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text("Can't reach The Gavel right now.", style: body(15)),
                  const SizedBox(height: 12),
                  Btn('Try again', onTap: () => setState(() => _age = _load())),
                  const SizedBox(height: 4),
                  Btn('Sign out', kind: BtnKind.ghost, onTap: () => Supabase.instance.client.auth.signOut()),
                ],
              ),
            ),
          ),
        );
      }
      if (snap.data == null) return BirthDateScreen(onDone: () => setState(() => _age = _load()));
      return const HomeShell();
    },
  );
}
