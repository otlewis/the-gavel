import 'package:supabase_flutter/supabase_flutter.dart';

import 'profiles.dart';

/// What someone has done in a role, counted by The Arena from the rooms
/// themselves: rooms moderated or scorecards given, and stars from debaters.
class RoleRecord {
  final int rooms;
  final double? rating;
  final int ratings;
  const RoleRecord({this.rooms = 0, this.rating, this.ratings = 0});
  RoleRecord.fromJson(Map<String, dynamic> j)
    : rooms = j['rooms'] ?? 0,
      rating = (j['rating'] as num?)?.toDouble(),
      ratings = j['ratings'] ?? 0;
}

/// Someone signed up to moderate, to judge, or both.
class Helper {
  final String id;
  RoleRecord? moderator;
  RoleRecord? judge;
  String bio = '';
  Set<String> topics = {};
  bool available = false;
  List<String> slots = const [];
  Helper(this.id);

  Profile? get profile => Profiles.instance.cached(id);
  bool get moderates => moderator != null;
  bool get judges => judge != null;
}

const allSlots = ['Weekday days', 'Weeknights', 'Saturdays', 'Sundays'];

/// The moderators and judges directory. Signing up is The Arena's own
/// (community_roles), so it shows in both apps; when you're free is The Gavel's.
class People {
  People._();
  static final instance = People._();

  SupabaseClient get _db => Supabase.instance.client;

  Future<List<Helper>> directory() async {
    final (mods, judges, free) = await (
      _db.rpc('community_directory', params: {'role': 'moderator'}),
      _db.rpc('community_directory', params: {'role': 'judge'}),
      _db.from('gavel_availability').select(),
    ).wait;
    final byId = <String, Helper>{};
    void add(List rows, bool mod) {
      for (final r in rows) {
        final h = byId.putIfAbsent(r['user_id'], () => Helper(r['user_id']));
        final rec = RoleRecord.fromJson(r);
        mod ? h.moderator = rec : h.judge = rec;
        if ((r['bio'] as String? ?? '').length > h.bio.length) h.bio = r['bio'];
        h.topics.addAll((r['categories'] as List? ?? const []).cast<String>());
        h.available = h.available || r['available'] == true;
      }
    }

    add(mods as List, true);
    add(judges as List, false);
    for (final r in free) {
      byId[r['user_id']]?.slots = (r['slots'] as List).cast<String>();
    }
    await Profiles.instance.load(byId.keys);
    return byId.values.where((h) => h.profile != null).toList();
  }

  /// The signed-in member's own sign-ups: role name to whether they're available.
  Future<Map<String, bool>> myRoles() async {
    final rows = await _db.from('community_roles').select('role, available').eq('user_id', Profiles.instance.me!);
    return {for (final r in rows) r['role'] as String: r['available'] == true};
  }

  Future<List<String>> mySlots() async {
    final row = await _db.from('gavel_availability').select('slots').eq('user_id', Profiles.instance.me!).maybeSingle();
    return ((row?['slots'] as List?) ?? const []).cast<String>();
  }

  Future<void> setRole(String role, bool on) => on
      ? _db.rpc('save_community_role', params: {'role': role})
      : _db.rpc('leave_community_role', params: {'role': role});

  Future<void> setSlots(List<String> slots) => _db.rpc('gavel_set_slots', params: {'slots': slots});
}
