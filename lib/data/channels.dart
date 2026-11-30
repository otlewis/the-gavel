import 'package:supabase_flutter/supabase_flutter.dart';

import 'profiles.dart';

enum ChannelKind { debate, pool, direct }

/// A push-to-talk channel in your list, with its last line.
class ChannelRow {
  final String id;
  final ChannelKind kind;
  final String? debateId;
  final String? poolRole;
  final String? other;
  final bool mine;
  final String? lastSender;
  final String lastBody;
  final num? lastSeconds;
  final DateTime? lastAt;
  final int unread;

  ChannelRow.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      kind = ChannelKind.values.byName(j['kind']),
      debateId = j['debate_id'],
      poolRole = j['pool_role'],
      other = j['other'],
      mine = j['mine'] == true,
      lastSender = j['last_sender'],
      lastBody = j['last_body'] ?? '',
      lastSeconds = j['last_seconds'],
      lastAt = j['last_at'] == null ? null : DateTime.parse(j['last_at']).toLocal(),
      unread = j['unread'] ?? 0;

  /// Someone spoke here in the last ten minutes.
  bool get active =>
      lastSender != null && lastAt != null && DateTime.now().difference(lastAt!) < const Duration(minutes: 10);
}

/// One line of a channel: someone spoke (who, how long), or a note from The
/// Gavel itself (no sender). What was said is never kept.
class Chirp {
  final String id;
  final String? sender;
  final num? seconds;
  final String body;
  final DateTime at;

  Chirp.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      sender = j['sender'],
      seconds = j['seconds'],
      body = j['body'] ?? '',
      at = DateTime.parse(j['created_at']).toLocal();

  bool get isNote => sender == null;
}

class Channels {
  Channels._();
  static final instance = Channels._();

  SupabaseClient get _db => Supabase.instance.client;

  Future<List<ChannelRow>> mine() async {
    final rows = await _db.rpc('gavel_my_channels') as List;
    final list = [for (final r in rows) ChannelRow.fromJson(r)];
    await Profiles.instance.load([
      for (final c in list) ...[c.other, c.lastSender],
    ]);
    return list;
  }

  Future<String?> forDebate(String debateId) async =>
      (await _db.from('gavel_channels').select('id').eq('debate_id', debateId).maybeSingle())?['id'] as String?;

  Future<String?> pool(String role) async =>
      (await _db.from('gavel_channels').select('id').eq('pool_role', role).maybeSingle())?['id'] as String?;

  Future<String> openDirect(String person) async =>
      await _db.rpc('gavel_open_direct', params: {'person': person}) as String;

  /// The last lines of [channel], oldest first.
  Future<List<Chirp>> chirps(String channel) async {
    final rows = await _db
        .from('gavel_chirps')
        .select()
        .eq('channel_id', channel)
        .order('created_at', ascending: false)
        .limit(80);
    final list = [for (final r in rows.reversed) Chirp.fromJson(r)];
    await Profiles.instance.load([for (final c in list) c.sender]);
    return list;
  }

  /// New lines in [channel] as they are written.
  RealtimeChannel watch(String channel, void Function(Chirp) onChirp) => _db.channel('gavel-chirps-$channel')
    ..onPostgresChanges(
      event: PostgresChangeEvent.insert,
      schema: 'public',
      table: 'gavel_chirps',
      filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'channel_id', value: channel),
      callback: (change) async {
        final chirp = Chirp.fromJson(change.newRecord);
        await Profiles.instance.load([chirp.sender]).catchError((_) {});
        onChirp(chirp);
      },
    )
    ..subscribe();

  Future<void> unwatch(RealtimeChannel live) => _db.removeChannel(live);

  Future<bool> canTalk(String channel) async => await _db.rpc('gavel_voice', params: {'channel': channel}) == true;
  Future<void> logChirp(String channel, double seconds) =>
      _db.rpc('gavel_log_chirp', params: {'channel': channel, 'seconds': seconds});
  Future<void> markRead(String channel) => _db.rpc('gavel_mark_read', params: {'channel': channel});
}
