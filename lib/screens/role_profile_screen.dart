import 'package:flutter/material.dart';

import '../data/channels.dart';
import '../data/people.dart';
import '../data/profiles.dart';
import '../theme.dart';
import '../widgets/icons.dart';
import '../widgets/invite_sheet.dart';
import '../widgets/paper.dart';
import '../widgets/sign_up_chips.dart';
import 'become_role_screen.dart';
import 'channel_screen.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Someone's moderator or judge profile: their picture and name, the record
/// (rooms moderated or scorecards, stars and how many gave them, since when),
/// their bio and topics, when they're free, and the last rooms they did it
/// in. Your own adds Available now, editing your details and stepping down;
/// someone else's, inviting them to a debate you host and talking to them.
class RoleProfileScreen extends StatefulWidget {
  final String userId;
  final CommunityRole role;
  const RoleProfileScreen({super.key, required this.userId, required this.role});

  @override
  State<RoleProfileScreen> createState() => _RoleProfileScreenState();
}

class _RoleProfileScreenState extends State<RoleProfileScreen> {
  People get _people => People.instance;
  bool get _mine => widget.userId == Profiles.instance.me;
  CommunityRole get _role => widget.role;

  RoleDetails? _details;
  RoleRecord _record = const RoleRecord();
  List<RoleRoom> _history = const [];
  List<String> _slots = const [];
  bool _loaded = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final (signedUp, records, history, slots, _) = await (
        _people.signedUp(widget.userId),
        _people.records(widget.userId),
        _people.history(widget.userId, _role),
        _people.slotsOf(widget.userId),
        Profiles.instance.get(widget.userId),
      ).wait;
      if (!mounted) return;
      setState(() {
        _details = signedUp[_role];
        _record = records[_role] ?? const RoleRecord();
        _history = history;
        _slots = slots;
        _loaded = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loaded = true);
      toast(context, errorText(e), good: false);
    }
  }

  Future<void> _setAvailable(bool on) async {
    try {
      await _people.setAvailable(_role, on);
    } catch (e) {
      if (mounted) toast(context, errorText(e), good: false);
    }
    _load();
  }

  Future<void> _edit() async {
    final d = _details!;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BecomeRoleScreen(role: _role, editing: (bio: d.bio, topics: d.topics, available: d.available)),
      ),
    );
    _load();
  }

  Future<void> _leave() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Step down as a ${_role.title.toLowerCase()}?', style: heading(20)),
        content: Text(
          'You come off the list rooms pick from. Your record stays: sign up again any time and it’s all still there.',
          style: body(14, color: P.n300),
        ),
        actions: [
          Btn('Cancel', kind: BtnKind.ghost, onTap: () => Navigator.pop(ctx, false)),
          Btn('Step down', onTap: () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await _people.leave(_role);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) toast(context, errorText(e), good: false);
    }
  }

  Future<void> _talk() async {
    setState(() => _busy = true);
    try {
      final id = await Channels.instance.openDirect(widget.userId);
      if (mounted) Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChannelScreen(channelId: id)));
    } catch (e) {
      if (mounted) toast(context, errorText(e), good: false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _invite() async {
    final sent = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => InviteSheet(person: widget.userId, role: _role),
    );
    if (sent != null && mounted) toast(context, sent);
  }

  @override
  Widget build(BuildContext context) {
    final p = Profiles.instance.cached(widget.userId);
    final d = _details;
    return Scaffold(
      body: Paper(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
                child: Row(
                  children: [
                    IconBtn(PhosphorIconsRegular.caretLeft, tooltip: 'Back', onTap: () => Navigator.pop(context)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        _mine ? 'My ${_role.title.toLowerCase()} profile' : '${_role.title} profile',
                        style: heading(20),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: !_loaded
                    ? const Center(child: CircularProgressIndicator(color: P.accent, strokeWidth: 2))
                    : RefreshIndicator(
                        color: P.accent,
                        backgroundColor: P.surface,
                        onRefresh: _load,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          children: [
                            _header(p, d),
                            if (_mine && d != null) ...[
                              const SizedBox(height: 12),
                              SurfaceCard(
                                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('Available now', style: body(14, weight: FontWeight.w600)),
                                          Text(
                                            d.available
                                                ? 'Rooms see you at the top of the list.'
                                                : 'You’re listed below those who are available.',
                                            style: body(12, color: P.n500),
                                          ),
                                        ],
                                      ),
                                    ),
                                    PaperSwitch(value: d.available, label: 'Available now', onChanged: _setAvailable),
                                  ],
                                ),
                              ),
                            ],
                            if (d != null && (d.bio.isNotEmpty || d.topics.isNotEmpty)) ...[
                              _label('About'),
                              if (d.bio.isNotEmpty) Text(d.bio, style: body(15, height: 1.45)),
                              if (d.topics.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final t in d.topics)
                                      Tag(t.toUpperCase(), bg: Colors.transparent, fg: _role.ink, border: _role.color),
                                  ],
                                ),
                              ],
                            ],
                            if (d != null) ...[
                              _label(_mine ? 'When are you free?' : 'When they’re free'),
                              if (_mine)
                                const SlotChips()
                              else if (_slots.isEmpty)
                                Text('No times given yet.', style: body(14, color: P.n500))
                              else
                                for (final slot in _slots)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Row(
                                      children: [
                                        const Icon(PhosphorIconsRegular.calendarBlank, size: 16, color: P.accent),
                                        const SizedBox(width: 10),
                                        Text(slot, style: body(14)),
                                      ],
                                    ),
                                  ),
                            ],
                            _label(_role == CommunityRole.moderator ? 'Rooms moderated' : 'Debates judged'),
                            if (_history.isEmpty)
                              Text(
                                _mine ? 'None yet. Turn on Available now and rooms will find you.' : 'None yet.',
                                style: body(14, color: P.n500),
                              ),
                            for (final h in _history)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: SurfaceCard(
                                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                                  child: Row(
                                    children: [
                                      Icon(
                                        h.discussion ? PhosphorIconsRegular.chatsCircle : PhosphorIconsRegular.gavel,
                                        size: 20,
                                        color: _role.ink,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              h.topic,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: body(14),
                                            ),
                                            if (h.endedAt != null)
                                              Text(
                                                '${_months[h.endedAt!.month - 1]} ${h.endedAt!.day}, ${h.endedAt!.year}',
                                                style: body(12, color: P.n500),
                                              ),
                                          ],
                                        ),
                                      ),
                                      if (h.stars != null)
                                        Text(
                                          '★ ${h.stars!.toStringAsFixed(1)}',
                                          style: body(14, color: P.s300, weight: FontWeight.w600),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            if (_mine && d != null) ...[
                              const SizedBox(height: 20),
                              Btn(
                                'Edit my details',
                                kind: BtnKind.secondary,
                                icon: PhosphorIconsRegular.pencilSimple,
                                block: true,
                                onTap: _edit,
                              ),
                              const SizedBox(height: 4),
                              Center(
                                child: InkWell(
                                  onTap: _leave,
                                  child: Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Text(
                                      'Step down as a ${_role.title.toLowerCase()}',
                                      style: mono(13, color: P.s300),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            if (_mine && d == null) ...[
                              const SizedBox(height: 20),
                              Btn(
                                'Become a ${_role.title.toLowerCase()}',
                                block: true,
                                onTap: () async {
                                  await Navigator.of(
                                    context,
                                  ).push(MaterialPageRoute(builder: (_) => BecomeRoleScreen(role: _role)));
                                  _load();
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
              ),
              if (!_mine && _loaded)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Btn(
                          'Invite to a debate',
                          icon: PhosphorIconsRegular.envelopeSimple,
                          block: true,
                          onTap: d != null ? _invite : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Btn(
                        'Talk',
                        kind: BtnKind.secondary,
                        icon: PhosphorIconsRegular.microphone,
                        busy: _busy,
                        onTap: _talk,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(Profile? p, RoleDetails? d) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_role.tint, P.surface]),
      borderRadius: BorderRadius.circular(P.radiusLg),
      border: Border.all(color: _role.color.withValues(alpha: 0.4)),
    ),
    child: Column(
      children: [
        Row(
          children: [
            Avatar(
              id: widget.userId,
              initials: p?.initials ?? '',
              url: p?.avatarUrl,
              size: 64,
              border: Border.all(color: _role.color, width: 2),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p?.displayName ?? '', style: heading(21)),
                  if (p != null && p.username.isNotEmpty) Text('@${p.username}', style: body(13, color: P.n400)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      RoleIcon(moderator: _role == CommunityRole.moderator, size: 18),
                      const SizedBox(width: 6),
                      Text(
                        d == null ? 'NOT SIGNED UP' : _role.title.toUpperCase(),
                        style: mono(12, color: _role.ink, spacing: 1.2, weight: FontWeight.w500),
                      ),
                      if (d != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: d.available ? P.affBar : P.n600),
                        ),
                        const SizedBox(width: 4),
                        Text(d.available ? 'Available' : 'Away', style: body(12, color: P.n400)),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            _stat(
              _record.rating == null ? 'New' : '★ ${_record.rating!.toStringAsFixed(1)}',
              _record.ratings == 0 ? 'NO RATINGS YET' : '${_record.ratings} RATING${_record.ratings == 1 ? '' : 'S'}',
            ),
            _stat('${_record.rooms}', _role == CommunityRole.moderator ? 'ROOMS RUN' : 'SCORECARDS'),
            _stat(d == null ? '—' : '${d.joinedAt.month}/${d.joinedAt.year % 100}', 'SINCE'),
          ],
        ),
        const SizedBox(height: 8),
        Text('Counted from debates held in The Arena.', style: body(11, color: P.n500)),
      ],
    ),
  );

  Widget _stat(String value, String label) => Expanded(
    child: Column(
      children: [
        Text(value, style: body(20, weight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: mono(10, color: P.n500, spacing: 0.8),
        ),
      ],
    ),
  );

  Widget _label(String text) => Padding(padding: const EdgeInsets.only(top: 20, bottom: 8), child: SectionName(text));
}
