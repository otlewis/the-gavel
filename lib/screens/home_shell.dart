import 'package:flutter/material.dart';

import '../data/debates.dart';
import '../data/links.dart';
import '../push.dart';
import '../theme.dart';
import '../widgets/alerts.dart';
import 'board_screen.dart';
import 'channels_screen.dart';
import 'create_screen.dart';
import 'people_screen.dart';
import '../widgets/icons.dart';

/// The four tabs: Channels, Board, People, New debate.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  var _tab = 0;

  static const _tabs = [
    ('Channels', PhosphorIconsRegular.broadcast, PhosphorIconsFill.broadcast),
    ('Board', PhosphorIconsRegular.clipboardText, PhosphorIconsFill.clipboardText),
    ('People', PhosphorIconsRegular.usersThree, PhosphorIconsFill.usersThree),
    ('New debate', PhosphorIconsRegular.plusCircle, PhosphorIconsFill.plusCircle),
  ];

  @override
  void initState() {
    super.initState();
    Debates.instance.watch();
    Push.instance.start();
    Links.instance.tab.addListener(_openAsked);
    _openAsked();
  }

  @override
  void dispose() {
    Links.instance.tab.removeListener(_openAsked);
    super.dispose();
  }

  /// A link from The Arena asked for a tab (People or New debate).
  void _openAsked() {
    final t = Links.instance.tab.value;
    if (t == null) return;
    Links.instance.tab.value = null;
    if (mounted) setState(() => _tab = t);
  }

  @override
  Widget build(BuildContext context) => GavelAlerts(child: _shell(context));

  Widget _shell(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: const BoxDecoration(color: P.bg),
      child: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _tab,
          children: [
            const ChannelsScreen(),
            const BoardScreen(),
            const PeopleScreen(),
            CreateScreen(onPosted: () => setState(() => _tab = 0)),
          ],
        ),
      ),
    ),
    bottomNavigationBar: Container(
      decoration: const BoxDecoration(
        color: P.bg,
        border: Border(top: BorderSide(color: P.divider)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
          child: Row(
            children: [
              for (final (i, (label, icon, iconOn)) in _tabs.indexed)
                Expanded(
                  child: Semantics(
                    selected: _tab == i,
                    button: true,
                    child: InkWell(
                      onTap: () => setState(() => _tab = i),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 28,
                            height: 2,
                            decoration: BoxDecoration(
                              color: _tab == i ? P.scarlet : Colors.transparent,
                              borderRadius: BorderRadius.circular(1),
                              boxShadow: _tab == i ? const [BoxShadow(color: P.scarlet, blurRadius: 8)] : null,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Icon(_tab == i ? iconOn : icon, size: 24, color: _tab == i ? P.a300 : P.n500),
                          const SizedBox(height: 2),
                          Text(label, style: body(11, color: _tab == i ? P.a300 : P.n500)),
                          const SizedBox(height: 4),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
