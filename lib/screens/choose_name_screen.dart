import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/profiles.dart';
import '../theme.dart';
import '../widgets/paper.dart';

/// Asked of someone with a stand-in name ("Debater4821"): they signed in with
/// Apple, which gave no name, or their sign-up name wasn't allowed. It can't
/// be dismissed: the ways out are choosing a name or signing out.
class ChooseNameScreen extends StatefulWidget {
  final VoidCallback onDone;
  const ChooseNameScreen({super.key, required this.onDone});

  @override
  State<ChooseNameScreen> createState() => _ChooseNameScreenState();
}

class _ChooseNameScreenState extends State<ChooseNameScreen> {
  final _name = TextEditingController();
  var _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.length < 2) return toast(context, 'Enter at least 2 characters.', good: false);
    setState(() => _busy = true);
    try {
      // The server checks the name and stops asking once it's changed.
      await Profiles.instance.chooseName(name);
      widget.onDone();
    } catch (e) {
      if (mounted) toast(context, errorText(e), good: false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Scaffold(
      body: Paper(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Choose a name', style: heading(32)),
                const SizedBox(height: 6),
                Text('The name people will see in The Gavel and The Arena.', style: body(14, color: P.n400)),
                const SizedBox(height: 24),
                Field(
                  'Name',
                  child: TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 40,
                    autofillHints: const [AutofillHints.name],
                    style: body(14),
                    onSubmitted: (_) => _save(),
                  ),
                ),
                const SizedBox(height: 12),
                Btn('Continue', block: true, busy: _busy, onTap: _save),
                const SizedBox(height: 4),
                Btn('Sign out', kind: BtnKind.ghost, onTap: () => Supabase.instance.client.auth.signOut()),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
