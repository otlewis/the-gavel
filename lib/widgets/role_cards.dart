import 'package:flutter/material.dart';

import '../data/people.dart';
import '../data/profiles.dart';
import '../screens/become_role_screen.dart';
import '../screens/role_profile_screen.dart';
import '../theme.dart';
import 'icons.dart';
import 'paper.dart';
import 'sign_up_chips.dart';

/// "My Community Roles" (your moderator and judge profiles) and "Join the
/// Community" (the roles you haven't joined yet), as on The Arena's home
/// screen, where this used to live.
class CommunitySection extends StatelessWidget {
  const CommunitySection({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: MyHelp.instance.changes,
    builder: (context, _, _) {
      final mine = MyHelp.instance.roles;
      final open = [
        for (final r in CommunityRole.values)
          if (!mine.containsKey(r)) r,
      ];
      Future<void> go(Widget screen) async {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
        MyHelp.instance.load().catchError((Object e) => debugPrint('my help: $e'));
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (mine.isNotEmpty) ...[
            Text('My Community Roles', style: heading(18)),
            const SizedBox(height: 8),
            for (final r in CommunityRole.values)
              if (mine.containsKey(r))
                _RoleCard(
                  role: r,
                  title: 'My ${r.title} Profile',
                  subtitle: 'Your record, stars and availability',
                  onTap: () => go(RoleProfileScreen(userId: Profiles.instance.me!, role: r)),
                ),
            const SizedBox(height: 4),
            Text('When are you free?', style: body(12, color: P.n500)),
            const SizedBox(height: 6),
            const SlotChips(),
            const SizedBox(height: 16),
          ],
          if (open.isNotEmpty) ...[
            Text('Join the Community', style: heading(18)),
            const SizedBox(height: 8),
            for (final r in open)
              _RoleCard(
                role: r,
                title: 'Become ${r.title}',
                subtitle: r == CommunityRole.moderator
                    ? 'Read the guidelines and join as a moderator'
                    : 'Learn the rubric and join as a judge',
                onTap: () => go(BecomeRoleScreen(role: r)),
              ),
          ],
        ],
      );
    },
  );
}

class _RoleCard extends StatelessWidget {
  final CommunityRole role;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _RoleCard({required this.role, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: SurfaceCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: P.bg,
              borderRadius: BorderRadius.circular(P.radius),
              boxShadow: P.shadowSm,
            ),
            child: Center(child: RoleIcon(moderator: role == CommunityRole.moderator, size: 30)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: body(15, weight: FontWeight.w600)),
                Text(subtitle, style: body(13, color: P.n400)),
              ],
            ),
          ),
          const Icon(PhosphorIconsRegular.caretRight, size: 16, color: P.n600),
        ],
      ),
    ),
  );
}
