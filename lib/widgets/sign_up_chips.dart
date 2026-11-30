import 'package:flutter/material.dart';

import '../data/people.dart';
import '../data/profiles.dart';
import '../theme.dart';
import 'paper.dart';

/// Your own community roles and when you're free. Shown on the People tab
/// and on your profile; both stay in step through [changes].
class MyHelp {
  MyHelp._();
  static final instance = MyHelp._();

  Map<CommunityRole, RoleDetails> roles = {};
  List<String> slots = [];
  bool loaded = false;
  final changes = ValueNotifier(0);

  bool get listed => roles.isNotEmpty;

  Future<void> load() async {
    final (r, s) = await (People.instance.signedUp(), People.instance.slotsOf(Profiles.instance.me!)).wait;
    roles = r;
    slots = s;
    loaded = true;
    changes.value++;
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

/// "When are you free?": the times a moderator or judge can be asked for.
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
            onTap: () async {
              try {
                await MyHelp.instance.toggleSlot(slot);
              } catch (e) {
                if (context.mounted) toast(context, errorText(e), good: false);
              }
            },
          ),
      ],
    ),
  );
}

/// A grey uppercase section name.
class SectionName extends StatelessWidget {
  final String label;
  const SectionName(this.label, {super.key});

  @override
  Widget build(BuildContext context) => Kicker(label, color: P.n500);
}
