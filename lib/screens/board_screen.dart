import 'package:flutter/material.dart';

import '../data/channels.dart';
import '../data/debates.dart';
import '../data/profiles.dart';
import '../theme.dart';
import '../widgets/lobby_bar.dart';
import '../widgets/paper.dart';
import 'channel_screen.dart';
import '../widgets/icons.dart';

enum _Filter { all, moderator, judges }

/// Every debate looking for people, soonest first.
class BoardScreen extends StatefulWidget {
  const BoardScreen({super.key});

  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  List<Debate>? _debates;
  Object? _error;
  var _filter = _Filter.all;
  var _superMod = false;

  @override
  void initState() {
    super.initState();
    _load();
    Debates.instance.changes.addListener(_load);
    Debates.instance.amSuperMod().then((yes) {
      if (mounted && yes) setState(() => _superMod = true);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    Debates.instance.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final debates = await Debates.instance.board();
      if (mounted) {
        setState(() {
          _debates = debates;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _openChannel(Debate d) async {
    try {
      final id = await Channels.instance.forDebate(d.id);
      if (id == null || !mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChannelScreen(channelId: id)));
    } catch (e) {
      if (mounted) toast(context, errorText(e), good: false);
    }
  }

  Future<void> _delete(Debate d) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: P.surface,
        title: Text('Delete this debate?', style: heading(18)),
        content: Text(
          d.open
              ? 'It comes off the board for everyone, and the host and everyone seated are told.'
              : 'It comes off the board for everyone.',
          style: body(14, color: P.n500),
        ),
        actions: [
          Btn('Not now', kind: BtnKind.ghost, onTap: () => Navigator.pop(ctx, false)),
          Btn('Delete', onTap: () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (sure != true) return;
    try {
      await Debates.instance.delete(d.id);
      if (mounted) toast(context, 'Debate deleted');
      _load();
    } catch (e) {
      if (mounted) toast(context, errorText(e), good: false);
    }
  }

  Future<void> _volunteer(Debate d, SeatRole role) async {
    try {
      await Debates.instance.takeSeat(d.id, role);
      if (mounted) toast(context, 'Seat taken · you can talk in its channel now');
      _load();
    } catch (e) {
      if (mounted) toast(context, errorText(e), good: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final d in _debates ?? const <Debate>[])
        if (switch (_filter) {
          _Filter.all => true,
          _Filter.moderator => d.open && d.openSeats(SeatRole.moderator) > 0,
          _Filter.judges => d.open && d.openSeats(SeatRole.judge) > 0,
        })
          d,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BrandHeader('Debate board'),
              const SizedBox(height: 12),
              Seg<_Filter>(
                options: const [
                  (_Filter.all, 'All'),
                  (_Filter.moderator, 'Needs moderator'),
                  (_Filter.judges, 'Needs judges'),
                ],
                value: _filter,
                onChanged: (f) => setState(() => _filter = f),
              ),
            ],
          ),
        ),
        Expanded(
          child: _debates == null
              ? Center(
                  child: _error == null
                      ? const CircularProgressIndicator(color: P.accent, strokeWidth: 2)
                      : Btn('Try again', onTap: _load),
                )
              : RefreshIndicator(
                  color: P.accent,
                  backgroundColor: P.surface,
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    children: [
                      for (final d in shown) Padding(padding: const EdgeInsets.only(bottom: 10), child: _card(d)),
                      if (shown.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 24),
                          child: Text(
                            _filter == _Filter.all
                                ? 'No debates on the board yet. Use New debate to post the first.'
                                : 'Every debate in this view has its roles filled.',
                            style: body(14, color: P.n500),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Widget _card(Debate d) {
    final me = Profiles.instance.me;
    final mod = d.holding(SeatRole.moderator).firstOrNull;
    final judges = d.holding(SeatRole.judge).length;
    final needMod = d.openSeats(SeatRole.moderator) > 0;
    final needJudge = d.openSeats(SeatRole.judge) > 0;
    final mine = d.seatOf(me);
    final debaterOpen = d.openSeats(SeatRole.affirmative) + d.openSeats(SeatRole.negative) > 0;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(P.radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE8E4F3), P.surface],
          stops: [0, 0.6],
        ),
        border: Border.all(color: P.accent.withValues(alpha: 0.22)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 2,
            decoration: const BoxDecoration(gradient: LinearGradient(colors: [P.accent, P.scarlet])),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${d.style.label} · ${whenLabel(d.startsAt)}'.toUpperCase(),
                        style: mono(10, color: P.accent, spacing: 1),
                      ),
                    ),
                    if (_superMod)
                      IconBtn(PhosphorIconsRegular.trash, tooltip: 'Delete this debate', onTap: () => _delete(d)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(d.motion, style: heading(16).copyWith(height: 1.3)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Tag('${d.teamSize}v${d.teamSize} · ${d.filled}/${d.lobbySize} in lobby'),
                    if (d.started) const Tag.accent('Room open in The Arena'),
                    if (d.open && needMod) const Tag.scarlet('Needs moderator'),
                    if (mod != null) Tag('Moderator · ${Profiles.instance.nameOf(mod.userId)}'),
                    if (needJudge && d.open)
                      Tag.scarlet('Judges $judges/${d.judgesNeeded}')
                    else
                      Tag('Judges $judges/${d.judgesNeeded}'),
                    if (d.open && debaterOpen) const Tag('Debater seats open'),
                  ],
                ),
                const SizedBox(height: 10),
                LobbyBar(d),
                const SizedBox(height: 4),
                Text('${d.filled}/${d.lobbySize} roles filled', style: body(11, color: P.n400)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(PhosphorIconsRegular.userCircle, size: 14, color: P.n500),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Hosted by ${d.host == me ? 'you' : Profiles.instance.nameOf(d.host)}',
                        style: body(11, color: P.n500),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (d.open && needMod && mine != SeatRole.moderator)
                      Btn('Moderate', height: 36, onTap: () => _volunteer(d, SeatRole.moderator)),
                    if (d.open && needJudge && mine != SeatRole.judge)
                      Btn('Judge', height: 36, onTap: () => _volunteer(d, SeatRole.judge)),
                    Btn(
                      mine != null || d.host == me ? 'Open lobby' : 'Join lobby',
                      kind: BtnKind.secondary,
                      icon: PhosphorIconsRegular.armchair,
                      height: 36,
                      onTap: () => _openChannel(d),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
