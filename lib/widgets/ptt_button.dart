import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../data/profiles.dart';
import '../data/voice.dart';
import '../theme.dart';
import 'paper.dart';

/// The big hold-to-talk button and the line above it saying what's going on.
class PttPanel extends StatefulWidget {
  final ChannelVoice voice;

  /// Why you can't talk here, when you can't ("Take a seat to talk").
  final String lockedHint;
  final void Function(String message) onHint;
  const PttPanel({super.key, required this.voice, required this.lockedHint, required this.onHint});

  @override
  State<PttPanel> createState() => _PttPanelState();
}

class _PttPanelState extends State<PttPanel> {
  Timer? _tick;
  final _random = Random();
  List<double> _bars = List.filled(16, 4);

  ChannelVoice get _v => widget.voice;

  @override
  void initState() {
    super.initState();
    _v.addListener(_changed);
  }

  @override
  void didUpdateWidget(PttPanel old) {
    super.didUpdateWidget(old);
    if (old.voice != widget.voice) {
      old.voice.removeListener(_changed);
      _v.addListener(_changed);
    }
  }

  @override
  void dispose() {
    _v.removeListener(_changed);
    _tick?.cancel();
    super.dispose();
  }

  void _changed() {
    final live = _v.talking || _v.talker != null;
    if (live && _tick == null) {
      _tick = Timer.periodic(const Duration(milliseconds: 90), (_) {
        if (mounted) setState(() => _bars = [for (var i = 0; i < 16; i++) 4 + _random.nextDouble() * 22]);
      });
    } else if (!live) {
      _tick?.cancel();
      _tick = null;
    }
    if (mounted) setState(() {});
  }

  Future<void> _down() async {
    if (_v.talker != null || !_v.canTalk || _v.state != VoiceState.ready) return;
    HapticFeedback.mediumImpact();
    if (!await _v.start()) widget.onHint("Couldn't open the microphone. Check the app's permission in Settings.");
  }

  Future<void> _up() async {
    if (!_v.talking) return;
    HapticFeedback.lightImpact();
    final held = await _v.stop();
    if (held < 0.8) widget.onHint('Hold the button while you talk');
  }

  @override
  Widget build(BuildContext context) {
    final talkerName = Profiles.instance.cached(_v.talker)?.first ?? 'Someone';
    final (status, statusColor) = switch (_v) {
      ChannelVoice(state: VoiceState.connecting) => ('Connecting…', P.n500),
      ChannelVoice(state: VoiceState.failed) => ("Can't reach the channel", P.s300),
      ChannelVoice(talking: true) => ('Talking · ${secondsLabel(_v.talkingFor.inSeconds)} · release to stop', P.s300),
      ChannelVoice(talker: _?) => ('$talkerName is talking · ${secondsLabel(_v.talkerFor.inSeconds)}', P.n300),
      ChannelVoice(canTalk: false) => (widget.lockedHint, P.n500),
      _ => ('Hold to talk', P.n500),
    };
    final live = _v.talking || _v.talker != null;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [P.bg, P.bg, Color(0x00F6EFE1)],
          stops: [0, 0.7, 1],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 28,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (live) ...[
                  for (final h in _bars)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 90),
                      width: 3,
                      height: h,
                      margin: const EdgeInsets.only(right: 3),
                      decoration: BoxDecoration(
                        color: _v.talking ? P.scarlet : P.accent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  const SizedBox(width: 7),
                ],
                Flexible(
                  child: Text(
                    status,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: body(13, color: statusColor).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (_v.state == VoiceState.failed)
            SizedBox(
              height: 96,
              child: Center(child: Btn('Try again', onTap: _v.connect)),
            )
          else
            _button(),
        ],
      ),
    );
  }

  Widget _button() {
    if (_v.talking) {
      return Listener(
        onPointerUp: (_) => _up(),
        onPointerCancel: (_) => _up(),
        child: Semantics(
          button: true,
          label: 'Release to stop talking',
          child: Transform.scale(
            scale: 1.06,
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: P.s300),
                gradient: const RadialGradient(center: Alignment(0, -0.3), colors: [P.s600, P.s800]),
                boxShadow: [
                  BoxShadow(color: P.scarlet.withValues(alpha: 0.22), spreadRadius: 12),
                  BoxShadow(color: P.scarlet.withValues(alpha: 0.45), blurRadius: 48),
                ],
              ),
              child: const Icon(PhosphorIconsFill.microphone, size: 38, color: P.n100),
            ),
          ),
        ),
      );
    }
    if (_v.state == VoiceState.connecting) {
      return _still(
        const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: P.n600)),
      );
    }
    if (_v.talker != null) {
      return Semantics(
        label: 'Someone else is talking',
        child: Opacity(
          opacity: 0.7,
          child: Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: P.surface,
              border: Border.all(color: P.n700),
            ),
            child: const Icon(PhosphorIconsRegular.ear, size: 34, color: P.n500),
          ),
        ),
      );
    }
    if (!_v.canTalk) {
      return Semantics(
        label: widget.lockedHint,
        child: _still(const Icon(PhosphorIconsRegular.armchair, size: 34, color: P.n500)),
      );
    }
    return Listener(
      onPointerDown: (_) => _down(),
      onPointerUp: (_) => _up(),
      onPointerCancel: (_) => _up(),
      child: Semantics(
        button: true,
        label: 'Hold to talk',
        child: Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: P.accent),
            gradient: const RadialGradient(center: Alignment(0, -0.3), colors: [P.a800, P.a900]),
            boxShadow: [BoxShadow(color: P.accent.withValues(alpha: 0.08), spreadRadius: 8)],
          ),
          child: const Icon(PhosphorIconsFill.microphone, size: 38, color: P.a300),
        ),
      ),
    );
  }

  Widget _still(Widget child) => CustomPaint(
    painter: _Ring(),
    child: SizedBox(width: 96, height: 96, child: Center(child: child)),
  );
}

class _Ring extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = P.n600
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    const dashes = 36;
    const sweep = 2 * pi / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc((Offset.zero & size).deflate(1), i * sweep, sweep * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
