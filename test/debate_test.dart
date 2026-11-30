import 'package:flutter_test/flutter_test.dart';
import 'package:gavel/data/debates.dart';
import 'package:gavel/widgets/paper.dart';

Debate debate({int size = 2, bool mod = true, int judges = 3, List<Map<String, dynamic>> seats = const []}) =>
    Debate.fromJson({
      'id': 'd',
      'host': 'h',
      'motion': 'This house would ban private cars from city centres',
      'style': 'lincoln_douglas',
      'starts_at': '2026-12-05T19:00:00Z',
      'team_size': size,
      'need_moderator': mod,
      'judges_needed': judges,
      'status': 'open',
      'room_id': null,
      'gavel_seats': seats,
    });

Map<String, dynamic> seat(String who, String role, int minute) => {
  'user_id': who,
  'role': role,
  'taken_at': '2026-12-01T10:${minute.toString().padLeft(2, '0')}:00Z',
};

void main() {
  test('a lobby counts every seat it has', () {
    expect(debate().lobbySize, 8);
    expect(debate(mod: false, size: 1, judges: 1).lobbySize, 3);
    expect(debate(mod: false).roles, isNot(contains(SeatRole.moderator)));
  });

  test('seats are counted by role, in the order they were taken', () {
    final d = debate(seats: [seat('b', 'affirmative', 5), seat('a', 'affirmative', 1), seat('j', 'judge', 2)]);
    expect(d.holding(SeatRole.affirmative).map((s) => s.userId), ['a', 'b']);
    expect(d.openSeats(SeatRole.affirmative), 0);
    expect(d.openSeats(SeatRole.negative), 2);
    expect(d.openSeats(SeatRole.judge), 2);
    expect(d.filled, 3);
    expect(d.seatOf('j'), SeatRole.judge);
    expect(d.seatOf('nobody'), isNull);
  });

  test('the channel name comes from the motion and the format', () {
    expect(debate().shortName, 'Ban private cars · LD');
    expect(debate().style, DebateStyle.lincolnDouglas);
    expect(DebateStyle.of('something new'), DebateStyle.standard);
  });

  test('times read the way the design shows them', () {
    expect(whenLabel(DateTime(2026, 12, 5, 19)), 'Sat, Dec 5 · 7:00 PM');
    expect(whenLabel(DateTime(2026, 12, 13, 0, 5)), 'Sun, Dec 13 · 12:05 AM');
    expect(secondsLabel(8.4), '0:08');
    expect(secondsLabel(75), '1:15');
    expect(agoLabel(DateTime(2026, 12, 5, 10), now: DateTime(2026, 12, 5, 13)), '3h');
  });
}
