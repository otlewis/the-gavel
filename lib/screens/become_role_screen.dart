import 'package:flutter/material.dart';

import '../data/people.dart';
import '../theme.dart';
import '../widgets/icons.dart';
import '../widgets/paper.dart';

/// The rubric judges score with in The Arena (100 points a side).
const _rubric = [
  (
    30,
    'Substance & Evidence',
    'Logical consistency, freedom from fallacy, credible and in-context sources, relevance to the resolution.',
  ),
  (
    25,
    'Clash & Rebuttal',
    "Direct engagement with the opponent's actual argument; defense of own claims under attack; no strawmanning.",
  ),
  (
    20,
    'Weighing & Burden',
    'Impact calculus: magnitude, probability, timeframe. Framework and definitions. Did the affirmative meet its burden?',
  ),
  (
    15,
    'Delivery & Style',
    'Clarity, signposting, organization, pacing, presence. Capped so polish cannot outweigh argument.',
  ),
  (
    10,
    'Cross-Examination',
    'Quality of questions; honesty and responsiveness of answers; whether concessions were carried forward.',
  ),
];

const _moderatorDuties = [
  ('⏱️', 'Run the room', 'Start the debate, keep the clock, move through the phases.'),
  ('⚖️', 'Stay neutral', 'You keep order, you don’t take sides. Give both sides the same room.'),
  ('🧑‍⚖️', 'Seat the judges', 'Invite judges (the community’s first) and get scorecards in.'),
  ('🛡️', 'Keep it civil', 'Mute, time out or remove anyone who makes it personal.'),
  ('🏁', 'See it through', 'Open judging when the last phase ends, so the debate gets its result.'),
];

const _judgeDuties = [
  ('🎯', 'Judge the arguments', 'Not the person, not your own view. Vote for who argued it better.'),
  ('📋', 'Score with the rubric', 'Every side gets points on each criterion below.'),
  ('✍️', 'Explain your vote', 'A line or two of comments helps debaters get better.'),
  ('⚠️', 'Note conduct', 'Deduct for conduct only when it happened, by the guide.'),
  ('✅', 'Submit before you leave', 'A debate can’t be decided without its scorecards.'),
];

/// Becoming a moderator or a judge: what the role asks of you (for judges,
/// the rubric they score with), an agreement to it, then a short bio, the
/// topics you like to cover, and whether you're available now. With
/// [editing], it's just the details, to change them. Pops true once saved.
class BecomeRoleScreen extends StatefulWidget {
  final CommunityRole role;
  final ({String bio, List<String> topics, bool available})? editing;
  const BecomeRoleScreen({super.key, required this.role, this.editing});

  @override
  State<BecomeRoleScreen> createState() => _BecomeRoleScreenState();
}

class _BecomeRoleScreenState extends State<BecomeRoleScreen> {
  late final _bio = TextEditingController(text: widget.editing?.bio);
  late final _topics = {...?widget.editing?.topics};
  late bool _available = widget.editing?.available ?? true;
  late bool _agreed = widget.editing != null;
  bool _saving = false;

  CommunityRole get _role => widget.role;
  bool get _moderator => _role == CommunityRole.moderator;

  @override
  void dispose() {
    _bio.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await People.instance.save(
        _role,
        bio: _bio.text.trim(),
        topics: [
          for (final t in roleTopics)
            if (_topics.contains(t)) t,
        ],
        available: _available,
      );
      if (!mounted) return;
      toast(context, widget.editing != null ? 'Saved' : 'Welcome aboard! You’re a ${_role.title.toLowerCase()} now.');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      toast(context, errorText(e), good: false);
      setState(() => _saving = false);
    }
  }

  Widget _card(List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: P.surface, borderRadius: BorderRadius.circular(P.radius), boxShadow: P.shadowSm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
    ),
  );

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(text, style: heading(17)),
  );

  @override
  Widget build(BuildContext context) {
    final editing = widget.editing != null;
    final name = _role.title.toLowerCase();
    return Scaffold(
      body: Paper(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
                child: Row(
                  children: [
                    IconBtn(PhosphorIconsRegular.caretLeft, tooltip: 'Back', onTap: () => Navigator.pop(context)),
                    const SizedBox(width: 4),
                    Expanded(child: Text(editing ? 'Your $name details' : 'Become a $name', style: heading(20))),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: [
                    if (!editing) ...[
                      _card([
                        Row(
                          children: [
                            Container(
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                color: P.bg,
                                borderRadius: BorderRadius.circular(P.radiusLg),
                                boxShadow: P.shadowSm,
                              ),
                              child: Center(child: RoleIcon(moderator: _moderator, size: 34)),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                _moderator
                                    ? 'Moderators keep debates fair, on time and civil.'
                                    : 'Judges decide debates, fairly and by the rubric.',
                                style: body(16, weight: FontWeight.w600, height: 1.3),
                              ),
                            ),
                          ],
                        ),
                      ]),
                      _card([
                        _title('What it asks of you'),
                        for (final (emoji, head, text) in _moderator ? _moderatorDuties : _judgeDuties)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(emoji, style: const TextStyle(fontSize: 20)),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(head, style: body(14, weight: FontWeight.w600)),
                                      Text(text, style: body(13, color: P.n400, height: 1.35)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ]),
                      if (!_moderator)
                        _card([
                          _title('The rubric · 100 points a side'),
                          for (final (max, label, text) in _rubric)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 36,
                                    child: Text(
                                      '$max',
                                      style: mono(16, color: _role.color, weight: FontWeight.w500),
                                    ),
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(label, style: body(14, weight: FontWeight.w600)),
                                        Text(text, style: body(13, color: P.n400)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ]),
                      _card([
                        _title('How your record works'),
                        Text(
                          _moderator
                              ? 'Every room you moderate to the end counts. After a judged debate, its debaters can '
                                    'rate you 1 to 5 stars. Your record stays even if you step down and come back.'
                              : 'Every scorecard you submit counts. After the debate, its debaters can rate you 1 to 5 '
                                    'stars. Your record stays even if you step down and come back.',
                          style: body(13, color: P.n400, height: 1.4),
                        ),
                      ]),
                    ],
                    _card([
                      _title(editing ? 'About you' : 'Tell debaters about you'),
                      TextField(
                        controller: _bio,
                        maxLength: 200,
                        maxLines: 3,
                        minLines: 2,
                        textCapitalization: TextCapitalization.sentences,
                        style: body(14),
                        decoration: InputDecoration(
                          hintText: _moderator
                              ? 'e.g. Tight on time, fair to both sides.'
                              : 'e.g. Former debate coach. I weigh clash heavily.',
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Kicker('Topics you like · up to 5', color: P.n500),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final t in roleTopics)
                            PillChip(
                              t,
                              on: _topics.contains(t),
                              onTap: () => setState(() {
                                if (_topics.contains(t)) {
                                  _topics.remove(t);
                                } else if (_topics.length < 5) {
                                  _topics.add(t);
                                }
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Available now', style: body(14, weight: FontWeight.w600)),
                                Text(
                                  _available
                                      ? 'You’re at the top of the list when a room asks for a $name.'
                                      : 'You’re still listed, below those who are available.',
                                  style: body(12, color: P.n500),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          PaperSwitch(
                            value: _available,
                            label: 'Available now',
                            onChanged: (v) => setState(() => _available = v),
                          ),
                        ],
                      ),
                    ]),
                    if (!editing)
                      InkWell(
                        onTap: () => setState(() => _agreed = !_agreed),
                        borderRadius: BorderRadius.circular(P.radius),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                          child: Row(
                            children: [
                              Semantics(
                                checked: _agreed,
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: _agreed ? _role.color : Colors.transparent,
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(color: _agreed ? _role.color : P.n600, width: 1.5),
                                  ),
                                  child: _agreed ? const Icon(Icons.check, size: 16, color: P.surface) : null,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'I’ll ${_role.verb} fairly and follow these guidelines.',
                                  style: body(14, weight: FontWeight.w500),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Btn(
                  editing
                      ? 'Save'
                      : _agreed
                      ? 'Join as a $name'
                      : 'Agree to the guidelines to join',
                  block: true,
                  busy: _saving,
                  height: 48,
                  onTap: _agreed ? _save : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
