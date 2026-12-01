import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'profiles.dart';

/// A seat someone can take in a scheduled debate.
enum SeatRole {
  moderator('Moderator', 'moderator'),
  affirmative('Affirmative', 'affirmative'),
  negative('Negative', 'negative'),
  judge('Judges', 'judge');

  final String label;
  final String word;
  const SeatRole(this.label, this.word);

  static SeatRole of(String s) => values.firstWhere((r) => r.name == s, orElse: () => judge);
}

/// The Arena's debate styles, by the names The Gavel shows. A style with a
/// fixed team size keeps it.
enum DebateStyle {
  standard('standard', 'Standard', 'Standard', null),
  freestyle('freestyle', 'Freestyle', 'Freestyle', null),
  lincolnDouglas('lincoln_douglas', 'Lincoln-Douglas', 'LD', 1),
  publicForum('public_forum', 'Public Forum', 'PF', 2),
  policy('policy', 'Policy', 'Policy', 2),
  parliamentary('parliamentary', 'Parliamentary', 'Parli', 2),
  oxford('oxford', 'Oxford', 'Oxford', null);

  /// The Arena's own name for the style.
  final String key;
  final String label;
  final String short;
  final int? fixedTeam;
  const DebateStyle(this.key, this.label, this.short, this.fixedTeam);

  static DebateStyle of(String s) => values.firstWhere((r) => r.key == s, orElse: () => standard);
}

class Seat {
  final String userId;
  final SeatRole role;
  final DateTime takenAt;
  const Seat(this.userId, this.role, this.takenAt);
}

class Debate {
  final String id;
  final String host;
  final String motion;
  final DebateStyle style;
  final DateTime startsAt;
  final int teamSize;
  final bool needModerator;
  final int judgesNeeded;
  final String status;
  final String? roomId;
  final List<Seat> seats;

  Debate.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      host = j['host'],
      motion = j['motion'],
      style = DebateStyle.of(j['style']),
      startsAt = DateTime.parse(j['starts_at']).toLocal(),
      teamSize = j['team_size'],
      needModerator = j['need_moderator'],
      judgesNeeded = j['judges_needed'],
      status = j['status'],
      roomId = j['room_id'],
      seats = [
        for (final s in (j['gavel_seats'] as List? ?? const []))
          Seat(s['user_id'], SeatRole.of(s['role']), DateTime.parse(s['taken_at'])),
      ]..sort((a, b) => a.takenAt.compareTo(b.takenAt));

  bool get open => status == 'open';
  bool get started => status == 'started';

  List<SeatRole> get roles => [
    if (needModerator) SeatRole.moderator,
    SeatRole.affirmative,
    SeatRole.negative,
    SeatRole.judge,
  ];

  int capacity(SeatRole r) => switch (r) {
    SeatRole.moderator => needModerator ? 1 : 0,
    SeatRole.judge => judgesNeeded,
    _ => teamSize,
  };

  List<Seat> holding(SeatRole r) => [
    for (final s in seats)
      if (s.role == r) s,
  ];
  int openSeats(SeatRole r) => (capacity(r) - holding(r).length).clamp(0, 99);
  int get lobbySize => roles.fold(0, (n, r) => n + capacity(r));
  int get filled => roles.fold(0, (n, r) => n + holding(r).length.clamp(0, capacity(r)));
  SeatRole? seatOf(String? person) => seats.where((s) => s.userId == person).firstOrNull?.role;

  /// "Private cars · Oxford": a short name for the debate's channel.
  String get shortName {
    final words = motion
        .replaceFirst(RegExp(r'^this house (would|believes|regrets|supports)( that)?\s*', caseSensitive: false), '')
        .trim()
        .split(RegExp(r'\s+'))
        .take(3)
        .join(' ');
    final head = words.isEmpty ? motion : words[0].toUpperCase() + words.substring(1);
    return '$head · ${style.short}';
  }
}

typedef ArenaInvite = ({String id, String roomId, String inviter, bool moderator, String topic});

class Invite {
  final String id;
  final String debateId;
  final String invitee;
  final String inviter;
  final SeatRole role;
  final String status;
  Invite.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      debateId = j['debate_id'],
      invitee = j['invitee'],
      inviter = j['inviter'],
      role = SeatRole.of(j['role']),
      status = j['status'];
}

/// Scheduled debates and their seats. Every rule (who may take which seat,
/// who may invite, when the room opens) is the database's; this asks.
class Debates {
  Debates._();
  static final instance = Debates._();

  static const _cols = '*, gavel_seats(user_id, role, taken_at)';

  SupabaseClient get _db => Supabase.instance.client;

  /// Bumps when any debate, seat or invite changes, so open screens reload.
  final changes = ValueNotifier(0);
  RealtimeChannel? _live;
  Timer? _settle;

  void watch() {
    if (_live != null) return;
    void bump(_) {
      // A burst of changes (a room opening seats everyone) is one reload.
      _settle?.cancel();
      _settle = Timer(const Duration(milliseconds: 250), () => changes.value++);
    }

    _live = _db.channel('gavel-debates')
      ..onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', table: 'gavel_debates', callback: bump)
      ..onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', table: 'gavel_seats', callback: bump)
      ..onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', table: 'gavel_invites', callback: bump)
      ..onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', table: 'arena_invites', callback: bump)
      ..subscribe();
  }

  Future<void> unwatch() async {
    _settle?.cancel();
    final live = _live;
    _live = null;
    if (live != null) await _db.removeChannel(live);
  }

  Future<List<Debate>> _withPeople(List<Map<String, dynamic>> rows) async {
    final debates = [for (final r in rows) Debate.fromJson(r)];
    await Profiles.instance.load([
      for (final d in debates) ...[d.host, for (final s in d.seats) s.userId],
    ]);
    return debates;
  }

  /// Everything on the board: open debates, soonest first, and the ones
  /// that started in the last few hours.
  Future<List<Debate>> board() async {
    final since = DateTime.now().toUtc().subtract(const Duration(hours: 3)).toIso8601String();
    final rows = await _db
        .from('gavel_debates')
        .select(_cols)
        .or('status.eq.open,and(status.eq.started,starts_at.gt.$since)')
        .order('starts_at');
    return _withPeople(rows);
  }

  Future<Debate?> get(String id) async {
    final row = await _db.from('gavel_debates').select(_cols).eq('id', id).maybeSingle();
    return row == null ? null : (await _withPeople([row])).first;
  }

  Future<Map<String, Debate>> byIds(Iterable<String?> ids) async {
    final wanted = ids.whereType<String>().toSet().toList();
    if (wanted.isEmpty) return {};
    final rows = await _db.from('gavel_debates').select(_cols).inFilter('id', wanted);
    return {for (final d in await _withPeople(rows)) d.id: d};
  }

  Future<String> create({
    required String motion,
    required DebateStyle style,
    required DateTime startsAt,
    required int teamSize,
    required String mySide,
    required bool needModerator,
    required int judgesNeeded,
  }) async =>
      await _db.rpc(
            'gavel_create_debate',
            params: {
              'motion': motion,
              'style': style.key,
              'starts_at': startsAt.toUtc().toIso8601String(),
              'team_size': teamSize,
              'my_side': mySide,
              'need_moderator': needModerator,
              'judges_needed': judgesNeeded,
            },
          )
          as String;

  Future<void> takeSeat(String debate, SeatRole role) =>
      _db.rpc('gavel_take_seat', params: {'debate': debate, 'role': role.name});
  Future<void> leaveSeat(String debate) => _db.rpc('gavel_leave_seat', params: {'debate': debate});
  Future<void> removeFromSeat(String debate, String person) =>
      _db.rpc('gavel_remove_from_seat', params: {'debate': debate, 'person': person});
  Future<void> cancel(String debate) => _db.rpc('gavel_cancel_debate', params: {'debate': debate});

  /// Super mods only: removes [debate] with its seats and channel.
  Future<void> delete(String debate) => _db.rpc('gavel_delete_debate', params: {'debate': debate});

  /// Whether you're a super mod (who can delete any debate). Asked once.
  Future<bool> amSuperMod() => _superMod ??= () async {
    final me = Profiles.instance.me;
    if (me == null) return false;
    final row = await _db.from('super_mods').select('user_id').eq('user_id', me).maybeSingle();
    return row != null;
  }();
  Future<bool>? _superMod;
  Future<String> openRoom(String debate) async =>
      await _db.rpc('gavel_open_room', params: {'debate': debate}) as String;

  Future<void> invite(String debate, String person, SeatRole role) =>
      _db.rpc('gavel_invite', params: {'debate': debate, 'person': person, 'role': role.name});
  Future<void> answerInvite(String invite, bool accept) =>
      _db.rpc('gavel_answer_invite', params: {'invite': invite, 'accept': accept});

  /// Invitations to moderate or judge a room that is open in The Arena right
  /// now, sent to you from there and not yet answered.
  Future<List<ArenaInvite>> arenaInvites() async {
    final me = Profiles.instance.me;
    if (me == null) return [];
    final rows = await _db
        .from('arena_invites')
        .select('id, room_id, inviter, role, arena_rooms!inner(topic, status)')
        .eq('invitee', me)
        .eq('status', 'pending')
        .inFilter('arena_rooms.status', ['waiting', 'live', 'judging'])
        .order('created_at', ascending: false);
    await Profiles.instance.load([for (final r in rows) r['inviter'] as String]);
    return [
      for (final r in rows)
        (
          id: r['id'] as String,
          roomId: r['room_id'] as String,
          inviter: r['inviter'] as String,
          moderator: r['role'] == 'moderator',
          topic: (r['arena_rooms'] as Map?)?['topic'] as String? ?? '',
        ),
    ];
  }

  /// Accepting takes the seat in the Arena room (if it's still free).
  Future<void> answerArenaInvite(String invite, bool accept) =>
      _db.rpc('respond_arena_invite', params: {'invite_id': invite, 'accept': accept});

  /// Invites to you and from you (the database shows no others).
  Future<List<Invite>> invites() async {
    final rows = await _db.from('gavel_invites').select().order('created_at', ascending: false);
    return [for (final r in rows) Invite.fromJson(r)];
  }
}
