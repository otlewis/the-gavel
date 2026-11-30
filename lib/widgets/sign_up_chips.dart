import 'package:flutter/material.dart';

import '../data/people.dart';
import '../theme.dart';
import 'paper.dart';

/// Your own sign-up as a moderator or judge, and when you're free. Shown on
/// the People tab and on your profile; both stay in step through [changes].
class MyHelp {
  MyHelp._();
  static final instance = MyHelp._();

  Map<String, bool> roles = {};
  List<String> slots = [];
  bool loaded = false;
  final changes = ValueNotifier(0);

  bool get listed => roles.isNotEmpty;

  Future<void> load() async {
    final (r, s) = await (People.instance.myRoles(), People.instance.mySlots()).wait;
    roles = r;
    slots = s;
    loaded = true;
    changes.value++;
  }

  Future<void> toggleRole(String role) async {
    final on = !roles.containsKey(role);
    await People.instance.setRole(role, on);
    await load();
  }

  Future<void> toggleSlot(String slot) async {
    final next = slots.contains(slot) ? (slots.toList()..remove(slot)) : [...slots, slot];
    await People.instance.setSlots(next);
    slots = next;
    changes.value++;
  }

  void forget() {
    roles = {};
    slots = [];
    loaded = false;
  }
}

class RoleChips extends StatelessWidget {
  const RoleChips({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: MyHelp.instance.changes,
    builder: (context, _, _) => Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (role, label) in const [('moderator', 'Moderate'), ('judge', 'Judge')])
          PillChip(
            label,
            check: true,
            on: MyHelp.instance.roles.containsKey(role),
            onTap: () => _try(context, () => MyHelp.instance.toggleRole(role)),
          ),
      ],
    ),
  );
}

class SlotChips extends StatelessWidget {
  const SlotChips({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: MyHelp.instance.changes,
    builder: (context, _, _) => Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final slot in allSlots)
          PillChip(
            slot,
            size: 12,
            on: MyHelp.instance.slots.contains(slot),
            onTap: () => _try(context, () => MyHelp.instance.toggleSlot(slot)),
          ),
      ],
    ),
  );
}

Future<void> _try(BuildContext context, Future<void> Function() work) async {
  try {
    await work();
  } catch (e) {
    if (context.mounted) toast(context, errorText(e), good: false);
  }
}

/// A grey uppercase section name.
class SectionName extends StatelessWidget {
  final String label;
  const SectionName(this.label, {super.key});

  @override
  Widget build(BuildContext context) => Kicker(label, color: P.n500);
}
