import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// A member, as The Arena knows them (the two apps share accounts).
class Profile {
  final String id;
  final String username;
  final String displayName;
  final String bio;
  final String? avatarUrl;

  const Profile({required this.id, this.username = '', required this.displayName, this.bio = '', this.avatarUrl});

  Profile.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      username = j['username'] ?? '',
      displayName = j['display_name'] ?? '',
      bio = j['bio'] ?? '',
      avatarUrl = j['avatar_url'];

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  String get first => displayName.trim().split(RegExp(r'\s+')).first;
}

/// Profiles, cached so lists don't refetch the same people.
class Profiles {
  Profiles._();
  static final instance = Profiles._();

  static const _cols = 'id, username, display_name, bio, avatar_url';
  final _cache = <String, Profile>{};

  SupabaseClient get _db => Supabase.instance.client;
  String? get me => _db.auth.currentUser?.id;

  Profile? cached(String? id) => id == null ? null : _cache[id];

  /// Someone's name for a line of text, if we have it yet.
  String nameOf(String? id) => id == me ? 'You' : (cached(id)?.displayName ?? 'Someone');

  Future<Profile> get(String id, {bool fresh = false}) async {
    if (!fresh && _cache[id] != null) return _cache[id]!;
    return _cache[id] = Profile.fromJson(await _db.from('profiles').select(_cols).eq('id', id).single());
  }

  /// Loads any of [ids] not already cached.
  Future<void> load(Iterable<String?> ids) async {
    final missing = ids.whereType<String>().where((id) => !_cache.containsKey(id)).toSet().toList();
    if (missing.isEmpty) return;
    final rows = await _db.from('profiles').select(_cols).inFilter('id', missing);
    for (final r in rows) {
      final p = Profile.fromJson(r);
      _cache[p.id] = p;
    }
  }

  /// Uploads a new profile picture (already shrunk to a JPEG) and points the
  /// profile at it. The version number makes phones fetch the new one.
  /// Whether this account has a stand-in name and is asked to choose one.
  Future<bool> needsName() async =>
      (await _db.from('profiles').select('needs_name').eq('id', me!).single())['needs_name'] == true;

  /// Sets the name people see. The server refuses one that isn't allowed.
  Future<void> chooseName(String name) async {
    await _db.from('profiles').update({'display_name': name}).eq('id', me!);
    _cache.remove(me);
  }

  Future<void> setAvatar(Uint8List jpeg) async {
    final path = '${me!}/avatar.jpg';
    final bucket = _db.storage.from('avatars');
    await bucket.uploadBinary(path, jpeg, fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'));
    final url = '${bucket.getPublicUrl(path)}?v=${DateTime.now().millisecondsSinceEpoch}';
    await _db.from('profiles').update({'avatar_url': url}).eq('id', me!);
    _cache.remove(me);
  }

  Future<void> removeAvatar() async {
    await _db.from('profiles').update({'avatar_url': null}).eq('id', me!);
    await _db.storage.from('avatars').remove(['${me!}/avatar.jpg']);
    _cache.remove(me);
  }

  void forgetAll() => _cache.clear();
}
