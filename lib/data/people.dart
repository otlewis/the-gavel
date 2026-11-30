import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';
import '../widgets/icons.dart';
import 'profiles.dart';

/// The two roles people sign up for in the community (The Arena's own
/// community_roles, so it shows in both apps).
enum CommunityRole {
  moderator('Moderator', 'Moderators', P.accent, P.a900, P.a300),
  judge('Judge', 'Judges', P.scarlet, P.s900, P.s300);

  final String title;
  final String plural;
  final Color color;
  final Color tint;
  final Color ink;
  const CommunityRole(this.title, this.plural, this.color, this.tint, this.ink);

  IconData get icon => this == moderator ? PhosphorIconsRegular.shieldCheck : PhosphorIconsRegular.gavel;
  String get verb => this == moderator ? 'moderate' : 'judge';

  /// What the record counts: rooms moderated, or scorecards submitted.
  String rooms(int n) => switch (this) {
    moderator => n == 1 ? '1 room moderated' : '$n rooms moderated',
    judge => n == 1 ? '1 scorecard' : '$n scorecards',
  };
}

/// What people can say they like to cover (up to five).
const roleTopics = [
  'Politics',
  'History',
  'Ethics',
  'Religion',
  'Science',
  'Tech',
  'Economy',
  'Sports',
  'Culture',
  'Philosophy',
];

/// When a moderator or judge is free (The Gavel's own addition).
const allSlots = ['Weekday days', 'Weeknights', 'Saturdays', 'Sundays'];

/// A record in a role, counted by The Arena from the rooms themselves.
class RoleRecord {
  final int rooms;

  /// Average stars from debaters (null: nobody has rated yet).
  final double? rating;
  final int ratings;
  const RoleRecord({this.rooms = 0, this.rating, this.ratings = 0});

  RoleRecord.fromJson(Map<String, dynamic> j)
    : rooms = (j['rooms'] as num?)?.toInt() ?? 0,
      rating = (j['rating'] as num?)?.toDouble(),
      ratings = (j['ratings'] as num?)?.toInt() ?? 0;

  /// "★ 4.6 (12)" or "New".
  String get stars => rating == null ? 'New' : '★ ${rating!.toStringAsFixed(1)} ($ratings)';
}

/// Someone signed up for a role, with their record.
class RoleProfile {
  final String userId;
  final CommunityRole role;
  final String bio;
  final List<String> topics;
  final bool available;
  final DateTime joinedAt;
  final RoleRecord record;
  List<String> slots = const [];

  RoleProfile.fromJson(Map<String, dynamic> j, this.role)
    : userId = j['user_id'],
      bio = j['bio'] ?? '',
      topics = List<String>.from(j['categories'] ?? const []),
      available = j['available'] != false,
      joinedAt = DateTime.parse(j['joined_at']).toLocal(),
      record = RoleRecord.fromJson(j);

  Profile? get profile => Profiles.instance.cached(userId);
}

typedef RoleDetails = ({String bio, List<String> topics, bool available, DateTime joinedAt});
typedef RoleRoom = ({String roomId, String topic, bool discussion, DateTime? endedAt, double? stars});

/// Signing up, the directory, records and ratings, through the database's
/// functions (which check who's asking).
class People {
  People._();
  static final instance = People._();

  SupabaseClient get _db => Supabase.instance.client;

  /// The roles [person] has signed up for (you, by default), with their details.
  Future<Map<CommunityRole, RoleDetails>> signedUp([String? person]) async {
    final rows = await _db.from('community_roles').select().eq('user_id', person ?? Profiles.instance.me!);
    return {
      for (final r in rows)
        CommunityRole.values.byName(r['role']): (
          bio: r['bio'] as String? ?? '',
          topics: List<String>.from(r['categories'] ?? const []),
          available: r['available'] != false,
          joinedAt: DateTime.parse(r['joined_at']).toLocal(),
        ),
    };
  }

  /// Everyone signed up for [role]: available first, then best rated, then most experienced.
  Future<List<RoleProfile>> directory(CommunityRole role) async {
    final (rows, free) = await (
      _db.rpc('community_directory', params: {'role': role.name}),
      _db.from('gavel_availability').select(),
    ).wait;
    final slots = {for (final r in free) r['user_id'] as String: (r['slots'] as List).cast<String>()};
    final people = [
      for (final r in rows as List) RoleProfile.fromJson(r, role)..slots = slots[r['user_id']] ?? const [],
    ];
    await Profiles.instance.load([for (final p in people) p.userId]);
    return [
      for (final p in people)
        if (p.profile != null) p,
    ];
  }

  /// [person]'s record as a moderator and as a judge.
  Future<Map<CommunityRole, RoleRecord>> records(String person) async {
    final rows = await _db.rpc('role_records', params: {'person': person}) as List;
    return {for (final r in rows) CommunityRole.values.byName(r['role']): RoleRecord.fromJson(r)};
  }

  /// The last rooms [person] moderated or judged.
  Future<List<RoleRoom>> history(String person, CommunityRole role) async {
    final rows = await _db.rpc('role_history', params: {'person': person, 'role': role.name}) as List;
    return [
      for (final r in rows)
        (
          roomId: r['room_id'] as String,
          topic: r['topic'] as String? ?? '',
          discussion: r['kind'] == 'discussion',
          endedAt: r['ended_at'] == null ? null : DateTime.parse(r['ended_at']).toLocal(),
          stars: (r['stars'] as num?)?.toDouble(),
        ),
    ];
  }

  /// Signs you up for [role], or saves your details in it.
  Future<void> save(CommunityRole role, {required String bio, required List<String> topics, required bool available}) =>
      _db.rpc(
        'save_community_role',
        params: {'role': role.name, 'bio': bio, 'categories': topics, 'available': available},
      );

  Future<void> setAvailable(CommunityRole role, bool available) =>
      _db.rpc('set_role_available', params: {'role': role.name, 'available': available});

  /// Steps down. The record stays: it's counted from the rooms.
  Future<void> leave(CommunityRole role) => _db.rpc('leave_community_role', params: {'role': role.name});

  Future<List<String>> slotsOf(String person) async {
    final row = await _db.from('gavel_availability').select('slots').eq('user_id', person).maybeSingle();
    return ((row?['slots'] as List?) ?? const []).cast<String>();
  }

  Future<void> setSlots(List<String> slots) => _db.rpc('gavel_set_slots', params: {'slots': slots});
}
