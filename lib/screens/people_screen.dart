import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../data/people.dart';
import '../data/profiles.dart';
import '../theme.dart';
import '../widgets/paper.dart';
import '../widgets/sign_up_chips.dart';
import 'me_screen.dart';
import 'person_screen.dart';

/// Everyone signed up to moderate or judge, and your own sign-up.
class PeopleScreen extends StatefulWidget {
  const PeopleScreen({super.key});

  @override
  State<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends State<PeopleScreen> {
  List<Helper>? _people;
  Object? _error;
  var _filter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
    MyHelp.instance.changes.addListener(_reloadList);
  }

  @override
  void dispose() {
    MyHelp.instance.changes.removeListener(_reloadList);
    super.dispose();
  }

  Future<void> _load() async {
    MyHelp.instance.load().catchError((Object e) => debugPrint('my help: $e'));
    await _reloadList();
  }

  Future<void> _reloadList() async {
    try {
      final people = await People.instance.directory();
      if (mounted) {
        setState(() {
          _people = people;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _open(Helper h) => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => h.id == Profiles.instance.me ? const MeScreen() : PersonScreen(helper: h)));

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final h in _people ?? const <Helper>[])
        if (_filter == 'all' || (_filter == 'moderator' ? h.moderates : h.judges)) h,
    ];
    final free = [
      for (final h in shown)
        if (h.available) h,
    ];
    final away = [
      for (final h in shown)
        if (!h.available) h,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BrandHeader('Moderators & judges'),
              const SizedBox(height: 12),
              Seg<String>(
                options: const [('all', 'All'), ('moderator', 'Moderators'), ('judge', 'Judges')],
                value: _filter,
                onChanged: (f) => setState(() => _filter = f),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: P.accent,
            backgroundColor: P.surface,
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                const _SignUpCard(),
                const SizedBox(height: 8),
                if (_people == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: Center(
                      child: _error == null
                          ? const CircularProgressIndicator(color: P.accent, strokeWidth: 2)
                          : Btn('Try again', onTap: _load),
                    ),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                    child: SectionName('Available · ${free.length}'),
                  ),
                  for (final h in free) _row(h, away: false),
                  if (free.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: Text('Nobody yet. Be the first to sign up.', style: body(13, color: P.n500)),
                    ),
                  if (away.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.fromLTRB(4, 16, 4, 4),
                      child: SectionName('Not available right now'),
                    ),
                    for (final h in away) _row(h, away: true),
                  ],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _row(Helper h, {required bool away}) {
    final p = h.profile!;
    final me = h.id == Profiles.instance.me;
    final line = h.slots.isNotEmpty
        ? h.slots.join(' · ')
        : (me ? "Add when you're free" : (h.bio.isNotEmpty ? h.bio : 'No times given yet'));
    return InkWell(
      borderRadius: BorderRadius.circular(P.radius),
      onTap: () => _open(h),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Avatar(id: p.id, initials: p.initials, url: p.avatarUrl, size: 42, color: away ? P.n800 : null),
                if (!away)
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: P.accent,
                        border: Border.all(color: P.bg, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          me ? 'You' : p.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: body(15, weight: FontWeight.w500, color: away ? P.n300 : P.text),
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (h.moderates) ...[
                        away ? const Tag('Moderator', size: 10) : const Tag.accent('Moderator', size: 10),
                        const SizedBox(width: 4),
                      ],
                      if (h.judges)
                        away ? const Tag('Judge', size: 10) : const Tag('Judge', size: 10, bg: P.s800, fg: P.s300),
                    ],
                  ),
                  Text(
                    line,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: body(13, color: away ? P.n500 : P.n400),
                  ),
                ],
              ),
            ),
            Icon(PhosphorIconsRegular.caretRight, size: 16, color: away ? P.n700 : P.n600),
          ],
        ),
      ),
    );
  }
}

class _SignUpCard extends StatelessWidget {
  const _SignUpCard();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: MyHelp.instance.changes,
    builder: (context, _, _) => Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: P.surface, borderRadius: BorderRadius.circular(P.radius), boxShadow: P.shadowSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Sign up to help', style: body(14, weight: FontWeight.w500)),
              ),
              Text(MyHelp.instance.listed ? "You're listed" : 'Not listed', style: body(12, color: P.n500)),
            ],
          ),
          const SizedBox(height: 10),
          const RoleChips(),
          if (MyHelp.instance.listed) ...[
            const SizedBox(height: 10),
            Text('When are you free?', style: body(12, color: P.n500)),
            const SizedBox(height: 6),
            const SlotChips(),
          ],
        ],
      ),
    ),
  );
}
