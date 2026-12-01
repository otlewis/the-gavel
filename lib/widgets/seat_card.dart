import 'package:flutter/material.dart';

import '../data/debates.dart';
import '../data/profiles.dart';
import '../theme.dart';
import 'paper.dart';
import 'icons.dart';

/// The debate at the top of its channel: format, time, motion, and a circle
/// for every seat. Tap an empty one to take it, your own to give it up.
class SeatCard extends StatefulWidget {
  final Debate debate;
  final void Function(SeatRole role) onTake;
  final VoidCallback onLeave;
  final void Function(Seat seat) onRemove;
  final VoidCallback onOpenRoom;
  final VoidCallback onGoToArena;
  const SeatCard({
    super.key,
    required this.debate,
    required this.onTake,
    required this.onLeave,
    required this.onRemove,
    required this.onOpenRoom,
    required this.onGoToArena,
  });

  @override
  State<SeatCard> createState() => _SeatCardState();
}

class _SeatCardState extends State<SeatCard> {
  var _open = true;

  @override
  Widget build(BuildContext context) {
    final d = widget.debate;
    final me = Profiles.instance.me;
    final mySeat = d.seatOf(me);
    final isHost = d.host == me;
    final runs = isHost || mySeat == SeatRole.moderator;
    final soon = d.startsAt.difference(DateTime.now()) <= const Duration(minutes: 15);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 12),
      decoration: BoxDecoration(color: P.surface, borderRadius: BorderRadius.circular(P.radius), boxShadow: P.shadowSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Kicker('${d.style.label} · ${whenLabel(d.startsAt)}')),
              Btn(
                _open ? 'Hide seats' : 'Show seats',
                kind: BtnKind.ghost,
                height: 30,
                fontSize: 12,
                onTap: () => setState(() => _open = !_open),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Text(d.motion, style: body(15, weight: FontWeight.w500, height: 1.3)),
          ),
          if (d.started) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Btn(
                'The room is open · take your seat in The Arena',
                icon: PhosphorIconsRegular.arrowSquareOut,
                block: true,
                onTap: widget.onGoToArena,
              ),
            ),
          ] else if (d.status != 'open') ...[
            const SizedBox(height: 8),
            Text(switch (d.status) {
              'cancelled' => 'The host cancelled this debate.',
              'finished' => 'This debate is over.',
              _ => 'The start time passed without a room.',
            }, style: body(13, color: P.s300)),
          ],
          if (_open && d.open) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Lobby · ${d.teamSize}v${d.teamSize} · ${d.filled}/${d.lobbySize} seats',
                      style: mono(12, color: P.n500),
                    ),
                  ),
                  Text(
                    mySeat != null ? "You're in" : (isHost ? "You're hosting" : 'Tap a seat to join'),
                    style: body(12, color: P.a300),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            for (final role in d.roles)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 78,
                      child: Text(
                        role.label,
                        style: body(
                          12,
                          color: switch (role) {
                            SeatRole.affirmative => P.aff,
                            SeatRole.negative => P.neg,
                            _ => P.n500,
                          },
                        ),
                      ),
                    ),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final s in d.holding(role)) _taken(s, me, isHost),
                          for (var i = 0; i < d.openSeats(role); i++) _empty(role),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            if (runs && soon)
              Padding(
                padding: const EdgeInsets.only(top: 2, right: 6),
                child: Btn(
                  'Open the room in The Arena now',
                  icon: PhosphorIconsRegular.gavel,
                  block: true,
                  onTap: widget.onOpenRoom,
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  'At the start time the room opens in The Arena with everyone in their seats.',
                  style: body(12, color: P.n500),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _taken(Seat s, String? me, bool isHost) {
    final p = Profiles.instance.cached(s.userId);
    final mine = s.userId == me;
    final name = p?.displayName ?? 'Member';
    return Tooltip(
      message: mine ? 'Your seat. Tap to give it up.' : name,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: mine ? widget.onLeave : (isHost ? () => widget.onRemove(s) : null),
        child: Avatar(
          id: s.userId,
          initials: mine ? 'YOU' : (p?.initials ?? '?'),
          url: mine ? null : p?.avatarUrl,
          size: 34,
          border: mine ? Border.all(color: P.scarlet, width: 2) : null,
        ),
      ),
    );
  }

  Widget _empty(SeatRole role) => Tooltip(
    message: 'Take ${role.word} seat',
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: () => widget.onTake(role),
      child: CustomPaint(
        painter: _DashedCircle(),
        child: const SizedBox(width: 34, height: 34, child: Icon(PhosphorIconsRegular.plus, size: 14, color: P.n500)),
      ),
    ),
  );
}

class _DashedCircle extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = P.n600
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final rect = Offset.zero & size;
    const dashes = 14;
    const sweep = 6.283185307 / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect.deflate(1), i * sweep, sweep * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
