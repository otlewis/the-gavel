import 'package:flutter/material.dart';

import '../data/debates.dart';
import '../theme.dart';

/// One short bar per seat: green and red for the two sides, purple for the
/// moderator, scarlet for judges, pale while still empty.
class LobbyBar extends StatelessWidget {
  final Debate debate;
  const LobbyBar(this.debate, {super.key});

  @override
  Widget build(BuildContext context) {
    final bars = <Color>[];
    void add(SeatRole role, Color color) {
      final held = debate.holding(role).length;
      for (var i = 0; i < debate.capacity(role); i++) {
        bars.add(i < held ? color : P.n800);
      }
    }

    add(SeatRole.affirmative, P.affBar);
    add(SeatRole.negative, P.negBar);
    add(SeatRole.moderator, P.accent);
    add(SeatRole.judge, P.scarlet);
    return Row(
      children: [
        for (final (i, c) in bars.indexed)
          Expanded(
            child: Container(
              height: 4,
              margin: EdgeInsets.only(left: i == 0 ? 0 : 3),
              decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2)),
            ),
          ),
      ],
    );
  }
}
