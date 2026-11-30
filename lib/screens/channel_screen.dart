import 'dart:io';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/channels.dart';
import '../data/debates.dart';
import '../data/profiles.dart';
import '../data/voice.dart';
import '../theme.dart';
import '../widgets/chirp_line.dart';
import '../widgets/paper.dart';
import '../widgets/ptt_button.dart';
import '../widgets/seat_card.dart';
import 'channels_screen.dart';

/// A push-to-talk channel: the debate and its seats (if it has one), who has
/// spoken, and the button. Opening it joins the channel's live call, so you
/// hear whoever is talking.
class ChannelScreen extends StatefulWidget {
  final String channelId;
  const ChannelScreen({super.key, required this.channelId});

  @override
  State<ChannelScreen> createState() => _ChannelScreenState();
}

class _ChannelScreenState extends State<ChannelScreen> {
  late final _voice = ChannelVoice(widget.channelId);
  final _scroll = ScrollController();
  RealtimeChannel? _live;
  Map<String, dynamic>? _channel;
  Debate? _debate;
  List<Chirp> _chirps = [];
  Object? _error;

  ChannelKind get _kind => ChannelKind.values.byName(_channel?['kind'] ?? 'debate');
  String? get _other {
    final c = _channel;
    if (c == null || _kind != ChannelKind.direct) return null;
    return c['person_a'] == Profiles.instance.me ? c['person_b'] : c['person_a'];
  }

  @override
  void initState() {
    super.initState();
    _load();
    _voice.connect();
    _live = Channels.instance.watch(widget.channelId, (chirp) {
      if (!mounted || _chirps.any((c) => c.id == chirp.id)) return;
      setState(() => _chirps = [..._chirps, chirp]);
      _toEnd();
      Channels.instance.markRead(widget.channelId).catchError((_) {});
    });
    Debates.instance.changes.addListener(_reloadDebate);
  }

  @override
  void dispose() {
    Debates.instance.changes.removeListener(_reloadDebate);
    final live = _live;
    if (live != null) Channels.instance.unwatch(live);
    _voice.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final channel = await Supabase.instance.client
          .from('gavel_channels')
          .select()
          .eq('id', widget.channelId)
          .single();
      final debateId = channel['debate_id'] as String?;
      final (debate, chirps) = await (
        debateId == null ? Future<Debate?>.value() : Debates.instance.get(debateId),
        Channels.instance.chirps(widget.channelId),
      ).wait;
      await Profiles.instance.load([channel['person_a'], channel['person_b']]);
      if (!mounted) return;
      setState(() {
        _channel = channel;
        _debate = debate;
        _chirps = chirps;
        _error = null;
      });
      _toEnd();
      Channels.instance.markRead(widget.channelId).catchError((_) {});
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _reloadDebate() async {
    final id = _debate?.id;
    if (id == null) return;
    final debate = await Debates.instance.get(id).catchError((_) => _debate);
    if (!mounted) return;
    setState(() => _debate = debate);
    // A seat taken or given up changes who has a microphone here.
    _voice.refreshPermission();
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
  });

  Future<void> _do(Future<void> Function() work, [String? done]) async {
    try {
      await work();
      if (mounted && done != null) toast(context, done);
      await _reloadDebate();
    } catch (e) {
      if (mounted) toast(context, errorText(e), good: false);
    }
  }

  Future<bool> _confirm(String title, String text, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title, style: heading(20)),
          content: Text(text, style: body(14, color: P.n300)),
          actions: [
            Btn('Not now', kind: BtnKind.ghost, onTap: () => Navigator.pop(context, false)),
            Btn(yes, onTap: () => Navigator.pop(context, true)),
          ],
        ),
      ) ==
      true;

  Future<void> _goToArena() async {
    final store = Uri.parse(Platform.isIOS ? arenaAppStoreUrl : arenaPlayStoreUrl);
    if (!await launchUrl(store, mode: LaunchMode.externalApplication) && mounted) {
      toast(context, 'Open The Arena to join the room.', good: false);
    }
  }

  String _roleOf(String? person) {
    final d = _debate;
    if (d == null || person == null) return '';
    if (d.host == person) return 'Host';
    return switch (d.seatOf(person)) {
      SeatRole.moderator => 'Moderator',
      SeatRole.judge => 'Judge',
      SeatRole.affirmative => 'Affirmative',
      SeatRole.negative => 'Negative',
      null => '',
    };
  }

  @override
  Widget build(BuildContext context) {
    final d = _debate;
    final c = _channel;
    final isHost = d != null && d.host == Profiles.instance.me;
    final title = c == null ? '' : channelName(_kind, debate: d, poolRole: c['pool_role'], other: _other);
    final subtitle = switch (_kind) {
      _ when c == null => '',
      ChannelKind.debate => d == null ? 'Debate' : '${d.filled}/${d.lobbySize} in lobby · Debate setup',
      ChannelKind.pool => 'Open to every ${c['pool_role'] == 'judge' ? 'judge' : 'moderator'}',
      ChannelKind.direct => 'One to one',
    };
    return Scaffold(
      body: Paper(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
                child: Row(
                  children: [
                    IconBtn(PhosphorIconsRegular.caretLeft, tooltip: 'Back', onTap: () => Navigator.pop(context)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: body(16, weight: FontWeight.w500),
                          ),
                          Text(subtitle, style: body(12, color: P.n500)),
                        ],
                      ),
                    ),
                    if (isHost && d.open)
                      IconBtn(
                        PhosphorIconsRegular.calendarX,
                        tooltip: 'Cancel this debate',
                        outlined: true,
                        onTap: () async {
                          if (await _confirm('Cancel this debate?', 'Everyone seated is told.', 'Cancel debate')) {
                            _do(() => Debates.instance.cancel(d.id), 'Debate cancelled');
                          }
                        },
                      ),
                  ],
                ),
              ),
              if (d != null)
                SeatCard(
                  debate: d,
                  onTake: (role) => _do(() => Debates.instance.takeSeat(d.id, role), 'Seat taken · you can talk now'),
                  onLeave: () => _do(() => Debates.instance.leaveSeat(d.id), 'Seat given up'),
                  onRemove: (seat) async {
                    final name = Profiles.instance.nameOf(seat.userId);
                    if (await _confirm('Take $name out of this seat?', 'They can take a seat again.', 'Remove')) {
                      _do(() => Debates.instance.removeFromSeat(d.id, seat.userId));
                    }
                  },
                  onOpenRoom: () => _do(() => Debates.instance.openRoom(d.id), 'The room is open in The Arena'),
                  onGoToArena: _goToArena,
                ),
              Expanded(
                child: c == null
                    ? Center(
                        child: _error == null
                            ? const CircularProgressIndicator(color: P.accent, strokeWidth: 2)
                            : Btn('Try again', onTap: _load),
                      )
                    : _chirps.isEmpty
                    ? Center(
                        child: Text('Nobody has spoken here yet.', style: body(13, color: P.n500)),
                      )
                    : ListView.separated(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                        itemCount: _chirps.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 14),
                        itemBuilder: (_, i) => ChirpLine(_chirps[i], role: _roleOf(_chirps[i].sender)),
                      ),
              ),
              PttPanel(
                voice: _voice,
                lockedHint: switch (_kind) {
                  ChannelKind.debate =>
                    d?.open == false && d?.started == false ? 'This debate is over' : 'Take a seat to talk',
                  ChannelKind.pool => 'Sign up in People to talk here',
                  ChannelKind.direct => "You can't talk here",
                },
                onHint: (m) => toast(context, m, good: false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
