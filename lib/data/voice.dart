import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'channels.dart';

enum VoiceState { connecting, ready, failed }

/// The live side of a push-to-talk channel: a LiveKit call everyone in the
/// channel listens to. Holding the button opens your microphone; letting go
/// closes it and notes in the channel that you spoke. One person at a time:
/// while someone else has the floor, the button waits.
class ChannelVoice extends ChangeNotifier {
  final String channelId;
  ChannelVoice(this.channelId);

  final Room _room = Room(roomOptions: const RoomOptions(adaptiveStream: true, dynacast: true));
  EventsListener<RoomEvent>? _events;

  VoiceState state = VoiceState.connecting;

  /// Whether the database gives you a microphone here.
  bool canTalk = false;
  bool talking = false;
  DateTime? _talkStart;

  /// Who else has the floor right now (their user id).
  String? talker;
  DateTime? talkerSince;

  bool _gone = false;

  Future<void> connect() async {
    state = VoiceState.connecting;
    _notify();
    try {
      final res = await Supabase.instance.client.functions.invoke('gavel-token', body: {'channel_id': channelId});
      final data = res.data as Map;
      canTalk = data['speak'] == true;
      if (_gone) return;
      _events?.dispose();
      _events = _room.createListener()
        ..on<TrackPublishedEvent>((_) => _lookForTalker())
        ..on<TrackUnpublishedEvent>((_) => _lookForTalker())
        ..on<TrackMutedEvent>((_) => _lookForTalker())
        ..on<TrackUnmutedEvent>((_) => _lookForTalker())
        ..on<TrackSubscribedEvent>((_) => _lookForTalker())
        ..on<ParticipantDisconnectedEvent>((_) => _lookForTalker())
        ..on<RoomDisconnectedEvent>((_) {
          if (_gone) return;
          talking = false;
          talker = null;
          state = VoiceState.failed;
          _notify();
        });
      await _room.connect(data['url'] as String, data['token'] as String);
      if (_gone) return unawaited(_room.disconnect());
      state = VoiceState.ready;
      _lookForTalker();
    } catch (e) {
      debugPrint('gavel voice: $e');
      state = VoiceState.failed;
      _notify();
    }
  }

  /// Taking or leaving a seat changes whether you may talk: ask again, and
  /// rejoin the call with the new permission.
  Future<void> refreshPermission() async {
    // While the call is still being joined, the answer it gets is already the current one.
    if (state != VoiceState.ready || talking) return;
    final now = await Channels.instance.canTalk(channelId).catchError((_) => canTalk);
    if (now == canTalk || _gone || state != VoiceState.ready) return;
    state = VoiceState.connecting;
    _notify();
    try {
      await _room.disconnect();
    } catch (e) {
      debugPrint('gavel rejoin: $e');
    }
    await connect();
  }

  void _lookForTalker() {
    String? found;
    for (final p in _room.remoteParticipants.values) {
      if (p.isMicrophoneEnabled()) {
        found = p.identity;
        break;
      }
    }
    if (found != talker) {
      talker = found;
      talkerSince = found == null ? null : DateTime.now();
    }
    _notify();
  }

  /// Button down. False if the floor is taken or the microphone won't open.
  Future<bool> start() async {
    if (state != VoiceState.ready || !canTalk || talking || talker != null) return false;
    talking = true;
    _talkStart = DateTime.now();
    _notify();
    try {
      await _room.localParticipant!.setMicrophoneEnabled(true);
      // Let go before the microphone was open: close it again.
      if (!talking) await _room.localParticipant!.setMicrophoneEnabled(false);
      return true;
    } catch (e) {
      debugPrint('gavel microphone: $e');
      talking = false;
      _notify();
      return false;
    }
  }

  /// Button up. Returns how long you held it, in seconds.
  Future<double> stop() async {
    if (!talking) return 0;
    talking = false;
    final held = DateTime.now().difference(_talkStart ?? DateTime.now()).inMilliseconds / 1000;
    _notify();
    try {
      await _room.localParticipant?.setMicrophoneEnabled(false);
    } catch (e) {
      debugPrint('gavel microphone off: $e');
    }
    if (held >= 0.8) {
      try {
        await Channels.instance.logChirp(channelId, held);
      } catch (e) {
        debugPrint('gavel log: $e');
      }
    }
    return held;
  }

  Duration get talkingFor => talking && _talkStart != null ? DateTime.now().difference(_talkStart!) : Duration.zero;
  Duration get talkerFor => talkerSince == null ? Duration.zero : DateTime.now().difference(talkerSince!);

  void _notify() {
    if (!_gone) notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    _events?.dispose();
    unawaited(_leave());
    super.dispose();
  }

  Future<void> _leave() async {
    try {
      await _room.disconnect();
      await _room.dispose();
    } catch (e) {
      debugPrint('gavel leave: $e');
    }
  }
}
