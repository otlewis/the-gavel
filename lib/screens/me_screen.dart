import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/channels.dart';
import '../data/debates.dart';
import '../data/profiles.dart';
import '../theme.dart';
import '../widgets/paper.dart';
import '../widgets/sign_up_chips.dart';
import 'channel_screen.dart';

/// Your own page: what you've signed up to do, when you're free, invites
/// waiting for an answer, and the debates you host or sit in.
class MeScreen extends StatefulWidget {
  const MeScreen({super.key});

  @override
  State<MeScreen> createState() => _MeScreenState();
}

class _MeScreenState extends State<MeScreen> {
  Profile? _me;
  List<Debate> _debates = [];
  List<Invite> _invites = [];
  Map<String, Debate> _invited = {};

  String get _id => Profiles.instance.me!;

  @override
  void initState() {
    super.initState();
    _load();
    Debates.instance.changes.addListener(_load);
  }

  @override
  void dispose() {
    Debates.instance.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      MyHelp.instance.load().catchError((Object e) => debugPrint('my help: $e'));
      final (me, debates, invites) = await (
        Profiles.instance.get(_id),
        Debates.instance.board(),
        Debates.instance.invites(),
      ).wait;
      final pending = [
        for (final i in invites)
          if (i.invitee == _id && i.status == 'pending') i,
      ];
      final invited = await Debates.instance.byIds(pending.map((i) => i.debateId));
      await Profiles.instance.load(pending.map((i) => i.inviter));
      if (!mounted) return;
      setState(() {
        _me = me;
        _debates = debates;
        _invites = [
          for (final i in pending)
            if (invited[i.debateId]?.open == true) i,
        ];
        _invited = invited;
      });
    } catch (e) {
      if (mounted) toast(context, errorText(e), good: false);
    }
  }

  Future<void> _openDebate(Debate d) async {
    final id = await Channels.instance.forDebate(d.id).catchError((_) => null);
    if (id != null && mounted) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChannelScreen(channelId: id)));
    }
  }

  Future<void> _answer(Invite i, bool accept) async {
    try {
      await Debates.instance.answerInvite(i.id, accept);
      if (mounted) toast(context, accept ? "You're in. Its channel is in your list." : 'Invite declined');
      _load();
    } catch (e) {
      if (mounted) toast(context, errorText(e), good: false);
    }
  }

  Future<void> _signOut() async {
    MyHelp.instance.forget();
    await Supabase.instance.client.auth.signOut();
    if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final me = _me;
    final hosting = [
      for (final d in _debates)
        if (d.host == _id) d,
    ];
    final seated = [
      for (final d in _debates)
        if (d.host != _id && d.seatOf(_id) != null) d,
    ];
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
                    Expanded(
                      child: Text(
                        'Profile',
                        textAlign: TextAlign.center,
                        style: body(14, color: P.n400),
                      ),
                    ),
                    const SizedBox(width: 40),
                  ],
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
                              BoxShadow(color: P.scarlet.withValues(alpha: 0.25), blurRadius: 24),
                            ],
                          ),
                          child: Avatar(
                            id: _id,
                            initials: me?.initials ?? '',
                            url: me?.avatarUrl,
                            size: 68,
                            color: P.a700,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(me?.displayName ?? '', style: heading(20)),
                              Text(
                                Supabase.instance.client.auth.currentUser?.email ?? '',
                                style: body(13, color: P.n400),
                              ),
                              const SizedBox(height: 2),
                              ValueListenableBuilder(
                                valueListenable: MyHelp.instance.changes,
                                builder: (context, _, _) => Text(
                                  '${MyHelp.instance.listed ? "You're listed" : 'Not listed'} in Moderators & judges',
                                  style: body(12, color: P.n500),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your name and photo are the ones on your Arena account. Change them in The Arena.',
                      style: body(12, color: P.n500),
                    ),
                    const SizedBox(height: 20),
                    const SectionName('I can'),
                    const SizedBox(height: 8),
                    const RoleChips(),
                    ValueListenableBuilder(
                      valueListenable: MyHelp.instance.changes,
                      builder: (context, _, _) => MyHelp.instance.listed
                          ? const Padding(
                              padding: EdgeInsets.only(top: 20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [SectionName('Availability'), SizedBox(height: 8), SlotChips()],
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    if (_invites.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const SectionName('Invitations'),
                      for (final i in _invites)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: SurfaceCard(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${Profiles.instance.nameOf(i.inviter)} asked you to '
                                  '${i.role == SeatRole.moderator ? 'moderate' : 'judge'} · '
                                  '${whenLabel(_invited[i.debateId]!.startsAt)}',
                                  style: body(11, color: P.s300),
                                ),
                                Text(_invited[i.debateId]!.motion, style: body(14, height: 1.35)),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Btn('Accept', height: 34, onTap: () => _answer(i, true)),
                                    const SizedBox(width: 8),
                                    Btn('Decline', kind: BtnKind.secondary, height: 34, onTap: () => _answer(i, false)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: 20),
                    const SectionName("Debates you're hosting"),
                    for (final d in hosting) _debateCard(d, whenLabel(d.startsAt), P.accent),
                    if (hosting.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('None yet. Use New debate to set one up.', style: body(13, color: P.n500)),
                      ),
                    if (seated.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const SectionName('Your seats'),
                      for (final d in seated)
                        _debateCard(d, '${d.seatOf(_id)!.word} seat · ${whenLabel(d.startsAt)}', P.s300),
                    ],
                    const SizedBox(height: 24),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Btn(
                        'Sign out',
                        kind: BtnKind.secondary,
                        icon: PhosphorIconsRegular.signOut,
                        height: 40,
                        onTap: _signOut,
                      ),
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

  Widget _debateCard(Debate d, String label, Color color) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: SurfaceCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      onTap: () => _openDebate(d),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label[0].toUpperCase() + label.substring(1), style: body(11, color: color)),
            Text(d.motion, style: body(14, height: 1.35)),
          ],
        ),
      ),
    ),
  );
}
