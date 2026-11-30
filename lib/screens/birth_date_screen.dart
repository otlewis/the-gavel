import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/safety.dart';
import '../theme.dart';
import '../widgets/paper.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

Future<DateTime?> pickBirthDate(BuildContext context, DateTime? current) {
  final now = DateTime.now();
  return showDatePicker(
    context: context,
    initialDate: current ?? DateTime(now.year - 20, 1, 1),
    firstDate: DateTime(now.year - 110),
    lastDate: now,
    initialEntryMode: DatePickerEntryMode.input,
    helpText: 'Date of birth',
  );
}

/// A field that shows the chosen birth date and opens the picker.
class BirthDateField extends StatelessWidget {
  final DateTime? value;
  final VoidCallback onTap;
  const BirthDateField({super.key, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(P.radius),
    child: InputDecorator(
      decoration: const InputDecoration(),
      child: Text(
        value == null ? 'Choose a date' : '${_months[value!.month - 1]} ${value!.day}, ${value!.year}',
        style: body(14, color: value == null ? P.n600 : P.text),
      ),
    ),
  );
}

/// Asked once of an account that has no birth date yet (the shared rule:
/// members are 13 or older, and some things are for adults only).
class BirthDateScreen extends StatefulWidget {
  final VoidCallback onDone;
  const BirthDateScreen({super.key, required this.onDone});

  @override
  State<BirthDateScreen> createState() => _BirthDateScreenState();
}

class _BirthDateScreenState extends State<BirthDateScreen> {
  DateTime? _birth;
  var _busy = false;

  Future<void> _save() async {
    if (_birth == null) return toast(context, 'Choose your date of birth.', good: false);
    setState(() => _busy = true);
    try {
      await Safety.instance.setBirthDate(_birth!);
      widget.onDone();
    } catch (e) {
      if (mounted) toast(context, errorText(e), good: false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Paper(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GavelMark(size: 72),
              const SizedBox(height: 14),
              Text('One more thing', style: heading(25)),
              const SizedBox(height: 4),
              Text(
                "What's your date of birth? It's asked once, kept private, and can't be changed later.",
                style: body(14, color: P.n400),
              ),
              const SizedBox(height: 16),
              Field(
                'Date of birth',
                child: BirthDateField(
                  value: _birth,
                  onTap: () async {
                    final d = await pickBirthDate(context, _birth);
                    if (d != null) setState(() => _birth = d);
                  },
                ),
              ),
              const SizedBox(height: 16),
              Btn('Continue', block: true, busy: _busy, onTap: _save),
              const SizedBox(height: 4),
              Btn('Sign out', kind: BtnKind.ghost, onTap: () => Supabase.instance.client.auth.signOut()),
            ],
          ),
        ),
      ),
    ),
  );
}
