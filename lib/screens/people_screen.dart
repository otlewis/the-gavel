import 'package:flutter/material.dart';

import '../data/people.dart';
import '../data/profiles.dart';
import '../theme.dart';
import '../widgets/icons.dart';
import '../widgets/paper.dart';
import '../widgets/role_cards.dart';
import '../widgets/sign_up_chips.dart';
import 'role_profile_screen.dart';

/// The community: your own roles (or the way to join), and everyone signed
/// up as a moderator or a judge. Search by name, filter by topic, the top
/// three on a podium, then the rest: available first, then best rated
/// (weighed by how many rated), then most experienced.
class PeopleScreen extends StatefulWidget {
  const PeopleScreen({super.key});

  @override
  State<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends State<PeopleScreen> {
  final _search = TextEditingController();
  final _people = <CommunityRole, List<RoleProfile>>{};
  var _role = CommunityRole.moderator;
  String? _topic;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    _load();
    MyHelp.instance.changes.addListener(_reloadList);
  }

  @override
  void dispose() {
    MyHelp.instance.changes.removeListener(_reloadList);
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    MyHelp.instance.load().catchError((Object e) => debugPrint('my help: $e'));
    await _reloadList();
  }

  Future<void> _reloadList() async {
    try {
      final (mods, judges) = await (
        People.instance.directory(CommunityRole.moderator),
        People.instance.directory(CommunityRole.judge),
      ).wait;
      if (!mounted) return;
      setState(() {
        _people[CommunityRole.moderator] = mods;
        _people[CommunityRole.judge] = judges;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  List<RoleProfile> get _shown {
    final q = _search.text.trim().toLowerCase();
    return [
      for (final p in _people[_role] ?? const <RoleProfile>[])
        if (_topic == null || p.topics.contains(_topic))
          if (q.isEmpty ||
              p.profile!.displayName.toLowerCase().contains(q) ||
              p.profile!.username.toLowerCase().contains(q))
            p,
    ];
  }

  Future<void> _open(RoleProfile p) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RoleProfileScreen(userId: p.userId, role: p.role),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final all = _people[_role];
    final shown = _shown;
    final podium = _topic == null && _search.text.isEmpty ? shown.take(3).toList() : const <RoleProfile>[];
    final rest = shown.skip(podium.length).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(padding: EdgeInsets.fromLTRB(20, 16, 20, 8), child: BrandHeader('Moderators & judges')),
        Expanded(
          child: RefreshIndicator(
            color: P.accent,
            backgroundColor: P.surface,
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                const CommunitySection(),
                const SizedBox(height: 8),
                Seg<CommunityRole>(
                  expand: true,
                  options: [for (final r in CommunityRole.values) (r, r.plural)],
                  value: _role,
                  onChanged: (r) => setState(() => _role = r),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _search,
                  style: body(14),
                  decoration: InputDecoration(
                    hintText: 'Search ${_role.plural.toLowerCase()}',
                    prefixIcon: const Icon(PhosphorIconsRegular.magnifyingGlass, size: 18, color: P.n500),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 34,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final t in [null, ...roleTopics])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: PillChip(t ?? 'All', on: _topic == t, onTap: () => setState(() => _topic = t)),
                        ),
                    ],
                  ),
                ),
                if (all == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: Center(
                      child: _error == null
                          ? const CircularProgressIndicator(color: P.accent, strokeWidth: 2)
                          : Btn('Try again', onTap: _load),
                    ),
                  )
                else if (shown.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 32),
                    child: Text(
                      all.isEmpty
                          ? 'Nobody has signed up as a ${_role.title.toLowerCase()} yet.'
                          : 'Nobody matches that.',
                      textAlign: TextAlign.center,
                      style: body(14, color: P.n500),
                    ),
                  ),
                if (podium.isNotEmpty) ...[
                  _label('Top ${_role.plural}'),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < 3; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(child: i < podium.length ? _podiumCard(podium[i], i) : const SizedBox()),
                      ],
                    ],
                  ),
                ],
                if (rest.isNotEmpty) ...[
                  _label(_topic == null ? 'All ${_role.plural}' : '${_role.plural} · $_topic'),
                  for (final p in rest) _row(p),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _label(String text) => Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 8), child: SectionName(text));

  Widget _podiumCard(RoleProfile p, int i) {
    final profile = p.profile!;
    const medals = [Color(0xFFE0B771), Color(0xFFC9C5BD), Color(0xFFCB8F5C)];
    return Material(
      color: _role.tint,
      borderRadius: BorderRadius.circular(P.radiusLg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(p),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Avatar(
                    id: profile.id,
                    initials: profile.initials,
                    url: profile.avatarUrl,
                    size: 48,
                    border: Border.all(color: _role.color, width: 2),
                  ),
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      width: 20,
                      height: 20,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: medals[i]),
                      child: Text(
                        '${i + 1}',
                        style: mono(11, color: P.n100, weight: FontWeight.w500),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                profile.id == Profiles.instance.me ? 'You' : profile.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: body(13, weight: FontWeight.w600),
              ),
              Text(
                p.record.stars,
                style: body(12, color: P.s300, weight: FontWeight.w600),
              ),
              Text(
                _role.rooms(p.record.rooms),
                textAlign: TextAlign.center,
                style: body(10, color: P.n400),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(RoleProfile p) {
    final profile = p.profile!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SurfaceCard(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        onTap: () => _open(p),
        child: Row(
          children: [
            Avatar(id: profile.id, initials: profile.initials, url: profile.avatarUrl, size: 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          profile.id == Profiles.instance.me ? 'You' : profile.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: body(15, weight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Tooltip(
                        message: p.available ? 'Available' : 'Away',
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: p.available ? P.affBar : P.n700),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    [
                      _role.rooms(p.record.rooms),
                      if (p.topics.isNotEmpty) p.topics.take(3).join(' · '),
                      if (p.slots.isNotEmpty) p.slots.join(' · '),
                    ].join('  ·  '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: body(12, color: P.n400),
                  ),
                  if (p.bio.isNotEmpty)
                    Text(
                      p.bio,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: body(12, color: P.n500).copyWith(fontStyle: FontStyle.italic),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              p.record.stars,
              style: body(13, color: p.record.rating == null ? P.n500 : P.s300, weight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
