import 'dart:async';

import 'package:flutter/material.dart';

import '../data/channels.dart';
import '../data/debates.dart';
import '../data/profiles.dart';
import '../theme.dart';
import '../widgets/lobby_bar.dart';
import '../widgets/paper.dart';
import 'channel_screen.dart';
import 'me_screen.dart';

/// What a channel is called in lists and at the top of its screen.
String channelName(ChannelKind kind, {Debate? debate, String? poolRole, String? other}) => switch (kind) {
  ChannelKind.debate => debate?.shortName ?? 'Debate',
  ChannelKind.pool => poolRole == 'judge' ? "Judges' bench" : 'Moderators',
  ChannelKind.direct => Profiles.instance.cached(other)?.displayName ?? 'Member',
};

/// Your push-to-talk channels: the next debate you're in, what's active now,
/// and the rest.
class ChannelsScreen extends StatefulWidget {
  const ChannelsScreen({super.key});

  @override
  State<ChannelsScreen> createState() => _ChannelsScreenState();
}

class _ChannelsScreenState extends State<ChannelsScreen> {
  List<ChannelRow>? _rows;
  Map<String, Debate> _debates = {};
  Profile? _me;
  Object? _error;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
    Debates.instance.changes.addListener(_load);
    // Lines in other channels arrive without a signal of their own.
    _poll = Timer.periodic(const Duration(seconds: 30), (_) => _load());
  }

  @override
  void dispose() {
    Debates.instance.changes.removeListener(_load);
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await Channels.instance.mine();
      final debates = await Debates.instance.byIds(rows.map((r) => r.debateId));
      final me = await Profiles.instance.get(Profiles.instance.me!);
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _debates = debates;
        _me = me;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _open(ChannelRow c) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChannelScreen(channelId: c.id)));
    _load();
  }

  String _preview(ChannelRow c) {
    if (c.lastAt == null) return 'Nothing yet';
    if (c.lastSender == null) return c.lastBody;
    return '${Profiles.instance.nameOf(c.lastSender)} spoke · ${secondsLabel(c.lastSeconds ?? 1)}';
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    final active = [
      for (final c in rows ?? const <ChannelRow>[])
        if (c.active) c,
    ];
    final quiet = [
      for (final c in rows ?? const <ChannelRow>[])
        if (!c.active && c.mine) c,
    ];
    final upcoming = [
      for (final c in rows ?? const <ChannelRow>[])
        if (c.mine && _debates[c.debateId]?.open == true) c,
    ]..sort((a, b) => _debates[a.debateId]!.startsAt.compareTo(_debates[b.debateId]!.startsAt));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: BrandHeader(
            'Channels',
            trailing: Semantics(
              button: true,
              label: 'Your profile',
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () async {
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MeScreen()));
                  _load();
                },
                child: Avatar(
                  id: _me?.id ?? '',
                  initials: _me?.initials ?? '',
                  url: _me?.avatarUrl,
                  size: 36,
                  color: P.a700,
                  border: Border.all(color: P.a700),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: rows == null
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
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                    children: [
                      if (upcoming.isNotEmpty)
                        _NextUp(debate: _debates[upcoming.first.debateId]!, onTap: () => _open(upcoming.first))
                      else
                        const _NoDebates(),
                      if (active.isNotEmpty) ...[
                        const _SectionLine('Active now', color: P.s300, bar: P.scarlet),
                        for (final c in active) _row(c, live: true),
                      ],
                      const _SectionLine('Your channels', color: P.a300, bar: P.accent, top: 16),
                      for (final c in quiet) _row(c, live: false),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Widget _row(ChannelRow c, {required bool live}) {
    final debate = _debates[c.debateId];
    // The same marks as everywhere else: the Arena's logo for a debate (where it
    // will be held), the role's own mark for its channel, the person's picture.
    final other = Profiles.instance.cached(c.other);
    final Widget mark = switch (c.kind) {
      ChannelKind.debate => ClipRRect(
        borderRadius: BorderRadius.circular(P.radius - 1),
        child: Image.asset('assets/images/arena-logo.png', width: 42, height: 42, fit: BoxFit.cover),
      ),
      ChannelKind.pool => RoleIcon(moderator: c.poolRole != 'judge', size: 26),
      ChannelKind.direct => Avatar(
        id: c.other ?? '',
        initials: other?.initials ?? '?',
        url: other?.avatarUrl,
        size: 42,
      ),
    };
    final side = debate != null
        ? '${debate.filled}/${debate.lobbySize} in lobby'
        : (c.lastAt == null ? '' : agoLabel(c.lastAt!));
    return InkWell(
      borderRadius: BorderRadius.circular(P.radius),
      onTap: () => _open(c),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: c.kind == ChannelKind.direct ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: c.kind == ChannelKind.direct ? null : BorderRadius.circular(P.radius),
                color: P.bg,
                border: live ? Border.all(color: P.scarlet, width: 1.5) : null,
                boxShadow: live ? [BoxShadow(color: P.scarlet.withValues(alpha: 0.3), blurRadius: 14)] : P.shadowSm,
              ),
              child: mark,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          channelName(c.kind, debate: debate, poolRole: c.poolRole, other: c.other),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: body(15, weight: FontWeight.w500),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(side, style: body(12, color: P.n500)),
                    ],
                  ),
                  Row(
                    children: [
                      if (live) ...[const _LiveDot(), const SizedBox(width: 6)],
                      Expanded(
                        child: Text(
                          _preview(c),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: body(13, color: live ? P.s300 : P.n400),
                        ),
                      ),
                      if (c.unread > 0) ...[const SizedBox(width: 8), Tag.scarlet('${c.unread}', size: 10)],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLine extends StatelessWidget {
  final String label;
  final Color color;
  final Color bar;
  final double top;
  const _SectionLine(this.label, {required this.color, required this.bar, this.top = 10});

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(8, top, 8, 6),
    child: Row(
      children: [
        Container(width: 14, height: 2, color: bar),
        const SizedBox(width: 8),
        Kicker(label, color: color),
      ],
    ),
  );
}

class _LiveDot extends StatefulWidget {
  const _LiveDot();

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: 1.0, end: 0.35).animate(_pulse),
    child: Container(
      width: 6,
      height: 6,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: P.scarlet,
        boxShadow: [BoxShadow(color: P.scarlet, blurRadius: 8)],
      ),
    ),
  );
}

/// The card at the top: the next debate you're in.
class _NextUp extends StatelessWidget {
  final Debate debate;
  final VoidCallback onTap;
  const _NextUp({required this.debate, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final faces = debate.seats.take(3).map((s) => Profiles.instance.cached(s.userId)).whereType<Profile>().toList();
    final open = debate.lobbySize - debate.filled;
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 8),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(P.radiusLg),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [P.a800, P.a900, P.s900],
            stops: [0, 0.55, 1],
          ),
          border: Border.all(color: P.accent.withValues(alpha: 0.35)),
          boxShadow: [BoxShadow(color: P.scarlet.withValues(alpha: 0.18), blurRadius: 30, offset: const Offset(0, 10))],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(P.radiusLg),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Transform.rotate(
                              angle: -0.035,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7),
                                decoration: BoxDecoration(
                                  border: Border.all(color: P.scarlet, width: 1.5),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text('NEXT UP', style: mono(10, color: P.scarlet, spacing: 1.2)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                whenLabel(debate.startsAt),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: body(12, color: P.a200),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(debate.motion, style: body(16, weight: FontWeight.w500, height: 1.3)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            for (final f in faces)
                              Padding(
                                padding: const EdgeInsets.only(right: 2),
                                child: Avatar(
                                  id: f.id,
                                  initials: f.initials,
                                  url: f.avatarUrl,
                                  size: 26,
                                  border: Border.all(color: P.a900, width: 2),
                                ),
                              ),
                            const SizedBox(width: 6),
                            Text(
                              open == 0 ? 'Every seat taken' : '$open ${open == 1 ? 'seat' : 'seats'} open',
                              style: body(12, color: P.a200),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        LobbyBar(debate),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Where it will be held: The Arena's own mark.
                  Transform.rotate(
                    angle: 0.087,
                    child: Container(
                      width: 78,
                      padding: const EdgeInsets.fromLTRB(4, 4, 4, 3),
                      decoration: const BoxDecoration(color: P.surface, boxShadow: P.shadowSm),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AspectRatio(
                            aspectRatio: 1,
                            child: Image.asset(
                              'assets/images/arena-logo.png',
                              fit: BoxFit.cover,
                              semanticLabel: 'Held in The Arena',
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text('IN THE ARENA', style: mono(7.5, color: P.n300, spacing: 0.6)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoDebates extends StatelessWidget {
  const _NoDebates();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 4, 0, 8),
    child: SurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Kicker('Nothing on your calendar'),
          const SizedBox(height: 4),
          Text(
            'Take a seat from the Board, or set up a debate of your own. Its channel shows up here.',
            style: body(14, color: P.n300, height: 1.4),
          ),
        ],
      ),
    ),
  );
}
