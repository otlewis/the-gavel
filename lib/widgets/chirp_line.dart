import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../data/channels.dart';
import '../data/profiles.dart';
import '../theme.dart';
import 'paper.dart';

/// One line of a channel: a note from The Gavel, or "who spoke, how long".
class ChirpLine extends StatelessWidget {
  final Chirp chirp;

  /// Their part in this debate ("Host", "Judge"), if any.
  final String role;
  const ChirpLine(this.chirp, {super.key, this.role = ''});

  /// The same bar heights every time for the same line.
  List<double> get _bars {
    var x = chirp.id.hashCode.abs() % 233280;
    return [for (var i = 0; i < 24; i++) 5 + ((x = (x * 9301 + 49297) % 233280) / 233280) * 15];
  }

  @override
  Widget build(BuildContext context) {
    if (chirp.isNote) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(PhosphorIconsRegular.info, size: 14, color: P.n500),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(chirp.body, style: body(12, color: P.n500, height: 1.35)),
          ),
        ],
      );
    }
    final p = Profiles.instance.cached(chirp.sender);
    final mine = chirp.sender == Profiles.instance.me;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Avatar(id: chirp.sender!, initials: p?.initials ?? '?', url: p?.avatarUrl, size: 32),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: Text(
                      mine ? 'You' : (p?.displayName ?? 'Member'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: body(13, weight: FontWeight.w500),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(role, style: body(11, color: P.n500)),
                  const Spacer(),
                  Text(clockTime(chirp.at), style: body(11, color: P.n600)),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
                decoration: BoxDecoration(
                  color: P.surface,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: P.shadowSm,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: P.accent),
                      ),
                      child: const Icon(PhosphorIconsFill.microphone, size: 12, color: P.accent),
                    ),
                    const SizedBox(width: 10),
                    for (final h in _bars)
                      Container(
                        width: 2,
                        height: h,
                        margin: const EdgeInsets.only(right: 2),
                        decoration: BoxDecoration(color: P.n600, borderRadius: BorderRadius.circular(1)),
                      ),
                    const SizedBox(width: 8),
                    Text(secondsLabel(chirp.seconds ?? 1), style: body(12, color: P.n400)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
