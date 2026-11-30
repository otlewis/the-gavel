import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../data/channels.dart';
import '../data/debates.dart';
import '../data/people.dart';
import '../data/profiles.dart';
import '../theme.dart';
import '../widgets/paper.dart';
import '../widgets/sign_up_chips.dart';
import 'channel_screen.dart';

/// A moderator or judge: what they've done (counted by The Arena), when
/// they're free, and a way to invite them or talk.
class PersonScreen extends StatefulWidget {
  final Helper helper;
  const PersonScreen({super.key, required this.helper});

  @override
  State<PersonScreen> createState() => _PersonScreenState();
}

class _PersonScreenState extends State<PersonScreen> {
  var _busy = false;

  Helper get _h => widget.helper;

  Future<void> _talk() async {
    setState(() => _busy = true);
    try {
      final id = await Channels.instance.openDirect(_h.id);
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
      builder: (_) => _InviteSheet(helper: _h),
    );
    if (sent != null && mounted) toast(context, sent);
  }

  @override
  Widget build(BuildContext context) {
    final p = _h.profile!;
    return Scaffold(
      body: Paper(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: IconBtn(PhosphorIconsRegular.caretLeft, tooltip: 'Back', onTap: () => Navigator.pop(context)),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  children: [
                    Row(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              const BoxShadow(color: P.a700, spreadRadius: 1),
                              BoxShadow(color: P.accent.withValues(alpha: 0.25), blurRadius: 24),
                            ],
                          ),
                          child: Avatar(id: p.id, initials: p.initials, url: p.avatarUrl, size: 68),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.displayName, style: heading(20)),
                              Text('@${p.username}', style: body(13, color: P.n400)),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                children: [
                                  if (_h.moderates) const Tag.accent('Moderator'),
                                  if (_h.judges) const Tag.accent('Judge'),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (_h.bio.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Text(_h.bio, style: body(14, color: P.n300, height: 1.5)),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        if (_h.judge != null) _stat('${_h.judge!.rooms}', 'Debates judged', _h.judge!),
                        if (_h.judge != null && _h.moderator != null) const SizedBox(width: 24),
                        if (_h.moderator != null) _stat('${_h.moderator!.rooms}', 'Moderated', _h.moderator!),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('Counted from debates held in The Arena.', style: body(12, color: P.n500)),
                    const SizedBox(height: 18),
                    const SectionName('Availability'),
                    const SizedBox(height: 8),
                    if (!_h.available)
                      Text('Not taking requests right now.', style: body(14, color: P.n500))
                    else if (_h.slots.isEmpty)
                      Text('No times given yet.', style: body(14, color: P.n500))
                    else
                      for (final slot in _h.slots)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              const Icon(PhosphorIconsRegular.calendarBlank, size: 16, color: P.accent),
                              const SizedBox(width: 10),
                              Text(slot, style: body(14)),
                            ],
                          ),
                        ),
                    if (_h.topics.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      const SectionName('Topics'),
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: [for (final t in _h.topics) Tag(t)]),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Btn(
                        'Invite to a debate',
                        icon: PhosphorIconsRegular.envelopeSimple,
                        block: true,
                        onTap: _h.available ? _invite : null,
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

  Widget _stat(String value, String label, RoleRecord rec) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(value, style: body(22, weight: FontWeight.w500)),
      Text(label, style: body(12, color: P.n500)),
      if (rec.rating != null)
        Text('${rec.rating!.toStringAsFixed(1)} ★ from ${rec.ratings}', style: body(12, color: P.a300)),
    ],
  );
}

/// The debates you host that still need what this person does.
class _InviteSheet extends StatefulWidget {
  final Helper helper;
  const _InviteSheet({required this.helper});

  @override
  State<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<_InviteSheet> {
  List<(Debate, SeatRole, bool)>? _targets;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final (debates, invites) = await (Debates.instance.board(), Debates.instance.invites()).wait;
      final h = widget.helper;
      final me = Profiles.instance.me;
      final targets = <(Debate, SeatRole, bool)>[];
      for (final d in debates.where((d) => d.host == me && d.open && d.seatOf(h.id) == null)) {
        for (final role in [if (h.moderates) SeatRole.moderator, if (h.judges) SeatRole.judge]) {
          if (d.openSeats(role) < 1) continue;
          final sent = invites.any((i) => i.debateId == d.id && i.invitee == h.id && i.role == role);
          targets.add((d, role, sent));
        }
      }
      if (mounted) setState(() => _targets = targets);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _send(Debate d, SeatRole role) async {
    try {
      await Debates.instance.invite(d.id, widget.helper.id, role);
      if (mounted) Navigator.pop(context, 'Invite sent to ${widget.helper.profile!.first}');
    } catch (e) {
      if (mounted) toast(context, errorText(e), good: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final targets = _targets;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Invite ${widget.helper.profile!.first} to…', style: heading(16)),
            const SizedBox(height: 10),
            if (targets == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: _error == null
                    ? const Center(child: CircularProgressIndicator(color: P.accent, strokeWidth: 2))
                    : Text(errorText(_error!), style: body(14, color: P.s300)),
              )
            else if (targets.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  "None of the debates you're hosting need a "
                  '${[if (widget.helper.moderates) 'moderator', if (widget.helper.judges) 'judge'].join(' or ')} right now.',
                  style: body(14, color: P.n500),
                ),
              )
            else
              for (final (d, role, sent) in targets)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Opacity(
                    opacity: sent ? 0.6 : 1,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(P.radius),
                      onTap: sent ? null : () => _send(d, role),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(P.radius),
                          border: Border.all(color: P.divider),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Kicker('${role == SeatRole.moderator ? 'Moderate' : 'Judge'} · ${whenLabel(d.startsAt)}'),
                            const SizedBox(height: 2),
                            Text(d.motion, style: body(14, height: 1.35)),
                            if (sent) Text('Invite sent', style: body(12, color: P.n500)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
