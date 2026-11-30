import 'package:flutter/material.dart';

import '../data/debates.dart';
import '../data/people.dart';
import '../data/profiles.dart';
import '../theme.dart';
import 'paper.dart';

/// The debates you host that still need a [role], to invite [person] to.
/// Pops with a line to show once an invite is sent.
class InviteSheet extends StatefulWidget {
  final String person;
  final CommunityRole role;
  const InviteSheet({super.key, required this.person, required this.role});

  @override
  State<InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<InviteSheet> {
  List<(Debate, bool)>? _targets;
  Object? _error;

  SeatRole get _seat => widget.role == CommunityRole.moderator ? SeatRole.moderator : SeatRole.judge;
  String get _first => Profiles.instance.cached(widget.person)?.first ?? 'them';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final (debates, invites) = await (Debates.instance.board(), Debates.instance.invites()).wait;
      final me = Profiles.instance.me;
      final targets = [
        for (final d in debates)
          if (d.host == me && d.open && d.seatOf(widget.person) == null && d.openSeats(_seat) > 0)
            (d, invites.any((i) => i.debateId == d.id && i.invitee == widget.person && i.role == _seat)),
      ];
      if (mounted) setState(() => _targets = targets);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _send(Debate d) async {
    try {
      await Debates.instance.invite(d.id, widget.person, _seat);
      if (mounted) Navigator.pop(context, 'Invite sent to $_first');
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
            Text('Invite $_first to ${widget.role.verb}…', style: heading(16)),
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
                  "None of the debates you're hosting need a ${widget.role.title.toLowerCase()} right now.",
                  style: body(14, color: P.n500),
                ),
              )
            else
              for (final (d, sent) in targets)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Opacity(
                    opacity: sent ? 0.6 : 1,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(P.radius),
                      onTap: sent ? null : () => _send(d),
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
                            Kicker(whenLabel(d.startsAt)),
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
