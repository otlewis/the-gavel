import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/channels.dart';
import '../data/debates.dart';
import '../data/profiles.dart';
import '../push.dart';
import '../screens/channel_screen.dart';
import '../theme.dart';
import 'paper.dart';

/// Alerts in the middle of the screen, on both iPhone and Android, for the
/// two things nobody should miss: someone inviting you to moderate or judge,
/// and a debate you're in opening its room in The Arena. They come up while
/// the app is open (and for anything still waiting when you open it); each
/// is shown once.
class GavelAlerts extends StatefulWidget {
  final Widget child;
  const GavelAlerts({super.key, required this.child});

  @override
  State<GavelAlerts> createState() => _GavelAlertsState();
}

class _GavelAlertsState extends State<GavelAlerts> with WidgetsBindingObserver {
  final _shownInvites = <String>{};
  final _shownStarts = <String>{};
  final _shownArena = <String>{};
  bool _showing = false;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Debates.instance.changes.addListener(_check);
    Push.instance.arrived.addListener(_check);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Debates.instance.changes.removeListener(_check);
    Push.instance.arrived.removeListener(_check);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    if (_checking || _showing || !mounted) return;
    _checking = true;
    try {
      final me = Profiles.instance.me;
      if (me == null) return;
      final (debates, invites) = await (Debates.instance.board(), Debates.instance.invites()).wait;
      final byId = {for (final d in debates) d.id: d};
      for (final i in invites) {
        final d = byId[i.debateId];
        if (i.invitee != me || i.status != 'pending' || d == null || !d.open || !_shownInvites.add(i.id)) continue;
        await Profiles.instance.load([i.inviter]);
        if (!mounted) return;
        await _invited(i, d);
      }
      for (final i in await Debates.instance.arenaInvites()) {
        if (!_shownArena.add(i.id)) continue;
        if (!mounted) return;
        await _invitedToArena(i);
      }
      for (final d in debates) {
        final mine = d.host == me || d.seatOf(me) != null;
        final fresh = DateTime.now().difference(d.startsAt).abs() < const Duration(hours: 1);
        if (!d.started || !mine || !fresh || !_shownStarts.add(d.id)) continue;
        if (!mounted) return;
        await _started(d);
      }
    } catch (e) {
      debugPrint('gavel alerts: $e');
    } finally {
      _checking = false;
    }
  }

  Future<T?> _alert<T>({
    required String kicker,
    required String title,
    required String text,
    required List<Widget> actions,
  }) async {
    _showing = true;
    HapticFeedback.heavyImpact();
    SystemSound.play(SystemSoundType.alert);
    try {
      return await showDialog<T>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Kicker(kicker, color: P.s300),
              const SizedBox(height: 6),
              Text(title, style: heading(20)),
            ],
          ),
          content: Text(text, style: body(15, color: P.n300, height: 1.4)),
          actionsAlignment: MainAxisAlignment.end,
          actions: actions,
        ),
      );
    } finally {
      _showing = false;
    }
  }

  Future<void> _invited(Invite i, Debate d) async {
    final verb = i.role == SeatRole.moderator ? 'moderate' : 'judge';
    final answer = await _alert<bool?>(
      kicker: 'Invitation',
      title: '${Profiles.instance.nameOf(i.inviter)} invited you to $verb',
      text: '“${d.motion}”\n${whenLabel(d.startsAt)}',
      actions: [
        Btn('Later', kind: BtnKind.ghost, onTap: () => Navigator.pop(context)),
        Btn('Decline', kind: BtnKind.secondary, onTap: () => Navigator.pop(context, false)),
        Btn('Accept', onTap: () => Navigator.pop(context, true)),
      ],
    );
    if (answer == null || !mounted) return;
    try {
      await Debates.instance.answerInvite(i.id, answer);
      if (mounted) toast(context, answer ? "You're in. Its channel is in your list." : 'Invite declined');
    } catch (e) {
      if (mounted) toast(context, errorText(e), good: false);
    }
  }

  /// Someone in a room in The Arena wants you there now, to moderate or judge.
  Future<void> _invitedToArena(ArenaInvite i) async {
    final verb = i.moderator ? 'moderate' : 'judge';
    final answer = await _alert<bool?>(
      kicker: 'Wanted in The Arena now',
      title: '${Profiles.instance.nameOf(i.inviter)} is asking you to $verb',
      text: '“${i.topic}”\nThe room is open in The Arena. Accept to take the seat, then open The Arena to go in.',
      actions: [
        Btn('Later', kind: BtnKind.ghost, onTap: () => Navigator.pop(context)),
        Btn('Decline', kind: BtnKind.secondary, onTap: () => Navigator.pop(context, false)),
        Btn('Accept', onTap: () => Navigator.pop(context, true)),
      ],
    );
    if (answer == null || !mounted) return;
    try {
      await Debates.instance.answerArenaInvite(i.id, answer);
      if (!mounted) return;
      if (!answer) return toast(context, 'Invite declined');
      final go = await _alert<bool>(
        kicker: 'You have the seat',
        title: 'Open The Arena to go in',
        text: 'You’re seated to $verb “${i.topic}”. The room is waiting for you in The Arena.',
        actions: [
          Btn('Not now', kind: BtnKind.ghost, onTap: () => Navigator.pop(context, false)),
          Btn('Go to The Arena', onTap: () => Navigator.pop(context, true)),
        ],
      );
      if (go == true) {
        await launchUrl(
          Uri.parse(Platform.isIOS ? arenaAppStoreUrl : arenaPlayStoreUrl),
          mode: LaunchMode.externalApplication,
        );
      }
    } catch (e) {
      if (mounted) toast(context, errorText(e), good: false);
    }
  }

  Future<void> _started(Debate d) async {
    final go = await _alert<String>(
      kicker: 'Starting now',
      title: 'Your debate is starting',
      text: '“${d.motion}”\nThe room is open in The Arena, with you in your seat.',
      actions: [
        Btn('Not now', kind: BtnKind.ghost, onTap: () => Navigator.pop(context)),
        Btn('Channel', kind: BtnKind.secondary, onTap: () => Navigator.pop(context, 'channel')),
        Btn('Go to The Arena', onTap: () => Navigator.pop(context, 'arena')),
      ],
    );
    if (!mounted) return;
    if (go == 'arena') {
      await launchUrl(
        Uri.parse(Platform.isIOS ? arenaAppStoreUrl : arenaPlayStoreUrl),
        mode: LaunchMode.externalApplication,
      );
    } else if (go == 'channel') {
      final id = await Channels.instance.forDebate(d.id).catchError((_) => null);
      if (id != null && mounted) {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChannelScreen(channelId: id)));
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
