import 'package:flutter/material.dart';

import '../data/channels.dart';
import '../data/debates.dart';
import '../theme.dart';
import '../widgets/paper.dart';
import 'channel_screen.dart';

/// Set up a debate: motion, format, time, team size, your side, and who it
/// still needs. Posting puts it on the board and opens its channel.
class CreateScreen extends StatefulWidget {
  final VoidCallback onPosted;
  const CreateScreen({super.key, required this.onPosted});

  @override
  State<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends State<CreateScreen> {
  final _motion = TextEditingController();
  var _style = DebateStyle.oxford;
  late DateTime _when = _defaultTime();
  var _size = 1;
  var _side = 'affirmative';
  var _needMod = true;
  var _judges = 3;
  var _tried = false;
  var _busy = false;

  /// Tomorrow at 7 PM.
  static DateTime _defaultTime() {
    final t = DateTime.now().add(const Duration(days: 1));
    return DateTime(t.year, t.month, t.day, 19);
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  bool get _motionBad => _motion.text.trim().length < 12;

  Future<void> _pickWhen() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _when.isBefore(now) ? now : _when,
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_when));
    if (time == null) return;
    setState(() => _when = DateTime(day.year, day.month, day.day, time.hour, time.minute));
  }

  Future<void> _submit() async {
    if (_motionBad) return setState(() => _tried = true);
    if (_when.isBefore(DateTime.now())) return toast(context, 'Pick a time that is still ahead.', good: false);
    setState(() => _busy = true);
    try {
      final id = await Debates.instance.create(
        motion: _motion.text.trim(),
        style: _style,
        startsAt: _when,
        teamSize: _size,
        mySide: _side,
        needModerator: _needMod,
        judgesNeeded: _judges,
      );
      final channel = await Channels.instance.forDebate(id);
      if (!mounted) return;
      _motion.clear();
      setState(() => _tried = false);
      toast(context, 'Posted to the debate board');
      widget.onPosted();
      if (channel != null) {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChannelScreen(channelId: channel)));
      }
    } catch (e) {
      if (mounted) toast(context, errorText(e), good: false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lobby = (_needMod ? 1 : 0) + _size * 2 + _judges;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Kicker('New debate'),
              const SizedBox(height: 2),
              Text('Set up a debate', style: heading(25)),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            children: [
              Field(
                'Motion',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _motion,
                      minLines: 3,
                      maxLines: 5,
                      maxLength: 200,
                      textCapitalization: TextCapitalization.sentences,
                      style: body(14),
                      decoration: const InputDecoration(hintText: 'This house would…', counterText: ''),
                      onChanged: (_) => _tried ? setState(() {}) : null,
                    ),
                    if (_tried && _motionBad)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('Write the full motion (at least 12 characters).', style: body(12, color: P.s300)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Field(
                'Format',
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final s in DebateStyle.values)
                      PillChip(
                        s.label,
                        on: _style == s,
                        onTap: () => setState(() {
                          _style = s;
                          _size = s.fixedTeam ?? _size;
                        }),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Field(
                'When',
                child: InkWell(
                  onTap: _pickWhen,
                  borderRadius: BorderRadius.circular(P.radius),
                  child: InputDecorator(
                    decoration: const InputDecoration(suffixIcon: Icon(Icons.expand_more, color: P.n500, size: 20)),
                    child: Text(whenLabel(_when), style: body(14)),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Field(
                'Teams',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Seg<int>(
                      expand: true,
                      options: [for (var n = 1; n <= 5; n++) (n, '${n}v$n')],
                      value: _size,
                      enabled: (n) => _style.fixedTeam == null || _style.fixedTeam == n,
                      onChanged: (n) => setState(() => _size = n),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$lobby-person lobby · ${_needMod ? '1 moderator · ' : ''}${_size * 2} debaters · '
                      '$_judges judge${_judges > 1 ? 's' : ''}',
                      style: mono(12, color: P.n400),
                    ),
                    if (_style.fixedTeam != null)
                      Text(
                        '${_style.label} is always ${_style.fixedTeam}v${_style.fixedTeam}.',
                        style: body(12, color: P.n500),
                      ),
                    if (_size >= 3)
                      Text('Hosting 3v3 and bigger needs the full Arena Pass.', style: body(12, color: P.n500)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Field(
                'Your side',
                child: Seg<String>(
                  expand: true,
                  options: const [('affirmative', 'Affirmative'), ('negative', 'Negative'), ('none', 'Not debating')],
                  value: _side,
                  colorOf: (s) => switch (s) {
                    'affirmative' => P.aff,
                    'negative' => P.neg,
                    _ => _side == 'none' ? P.accent : P.text,
                  },
                  onChanged: (s) => setState(() => _side = s),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Find a moderator', style: body(14)),
                        Text('Posted to the Moderators channel', style: body(12, color: P.n500)),
                      ],
                    ),
                  ),
                  Semantics(
                    toggled: _needMod,
                    label: 'Find a moderator',
                    child: GestureDetector(
                      onTap: () => setState(() => _needMod = !_needMod),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 46,
                        height: 28,
                        padding: const EdgeInsets.all(2),
                        alignment: _needMod ? Alignment.centerRight : Alignment.centerLeft,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: _needMod ? P.accent : P.divider),
                          color: _needMod ? P.a900 : Colors.transparent,
                        ),
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: _needMod ? P.accent : P.n600),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Field(
                'Judges needed',
                child: Seg<int>(
                  expand: true,
                  options: const [(1, '1'), (2, '2'), (3, '3')],
                  value: _judges,
                  onChanged: (n) => setState(() => _judges = n),
                ),
              ),
              const SizedBox(height: 18),
              Btn('Post to board & open lobby', block: true, busy: _busy, onTap: _submit),
            ],
          ),
        ),
      ],
    );
  }
}
