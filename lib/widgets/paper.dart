import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';
import 'icons.dart';

/// What to tell someone when something fails: the server's own sentence when
/// it has one.
String errorText(Object e) => switch (e) {
  PostgrestException(:final message) => message,
  AuthException(:final message) => message,
  FunctionException(:final details) when details is Map && details['error'] is String => details['error'] as String,
  _ => "That didn't work. Check your connection and try again.",
};

void toast(BuildContext context, String message, {bool good = true}) {
  final m = ScaffoldMessenger.maybeOf(context);
  m?.hideCurrentSnackBar();
  m?.showSnackBar(
    SnackBar(
      duration: const Duration(milliseconds: 2600),
      content: Row(
        children: [
          Icon(
            good ? PhosphorIconsFill.checkCircle : PhosphorIconsFill.warningCircle,
            color: good ? P.accent : P.s300,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(message)),
        ],
      ),
    ),
  );
}

/// The paper ground every screen sits on: a warm sheet, lighter top left.
class Paper extends StatelessWidget {
  final Widget child;
  const Paper({super.key, required this.child});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(color: P.bg),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(center: Alignment.topLeft, radius: 1.1, colors: [P.glow1, Color(0x00FEFAEF)]),
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(center: Alignment.bottomRight, radius: 0.9, colors: [P.glow2, Color(0x00F1E2CF)]),
        ),
        child: child,
      ),
    ),
  );
}

enum BtnKind { primary, secondary, ghost }

/// The design's buttons: outlined, never filled. Mono type.
class Btn extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final BtnKind kind;
  final IconData? icon;

  /// Drawn in place of [icon], for a mark that isn't an icon (Google's G).
  final Widget? leading;
  final bool block;
  final bool busy;
  final double height;
  final double fontSize;
  const Btn(
    this.label, {
    super.key,
    required this.onTap,
    this.kind = BtnKind.primary,
    this.icon,
    this.leading,
    this.block = false,
    this.busy = false,
    this.height = 44,
    this.fontSize = 13,
  });

  @override
  Widget build(BuildContext context) {
    final color = kind == BtnKind.secondary ? P.text : P.accent;
    final off = onTap == null || busy;
    final child = Opacity(
      opacity: onTap == null ? 0.45 : 1,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(P.radius),
          side: switch (kind) {
            BtnKind.primary => const BorderSide(color: P.accent),
            BtnKind.secondary => const BorderSide(color: P.divider),
            BtnKind.ghost => BorderSide.none,
          },
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: off ? null : onTap,
          splashColor: color.withValues(alpha: 0.12),
          highlightColor: color.withValues(alpha: 0.08),
          child: Container(
            constraints: BoxConstraints(minHeight: height),
            padding: EdgeInsets.symmetric(horizontal: kind == BtnKind.ghost ? 4 : 12, vertical: 6),
            child: Row(
              mainAxisSize: block ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (busy)
                  SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.5, color: color))
                else if (leading != null)
                  leading!
                else if (icon != null)
                  Icon(icon, size: 16, color: color),
                if (busy || icon != null || leading != null) const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    style: mono(fontSize, color: color),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return block ? SizedBox(width: double.infinity, child: child) : child;
  }
}

/// A round icon-only button, named for screen readers.
class IconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool outlined;
  const IconBtn(this.icon, {super.key, required this.tooltip, required this.onTap, this.outlined = false});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(P.radius),
        side: outlined ? const BorderSide(color: P.divider) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(width: 40, height: 40, child: Icon(icon, size: 20, color: outlined ? P.text : P.accent)),
      ),
    ),
  );
}

class Tag extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;
  final Color? border;
  final double size;
  const Tag(this.label, {super.key, this.bg = P.n800, this.fg = P.n100, this.border, this.size = 11});
  const Tag.accent(this.label, {super.key, this.size = 11}) : bg = P.a800, fg = P.a200, border = null;
  const Tag.scarlet(this.label, {super.key, this.size = 11}) : bg = P.s900, fg = P.s300, border = null;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: size < 11 ? 6 : 10, vertical: size < 11 ? 1 : 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(6),
      border: border == null ? null : Border.all(color: border!),
    ),
    child: Text(label, style: mono(size, color: fg, spacing: 0.2)),
  );
}

/// Small uppercase label: the accent kicker over a title, or a grey section name.
class Kicker extends StatelessWidget {
  final String label;
  final Color color;
  const Kicker(this.label, {super.key, this.color = P.accent});

  @override
  Widget build(BuildContext context) =>
      Text(label.toUpperCase(), style: body(11, color: color).copyWith(letterSpacing: 1.1));
}

/// The segmented control.
class Seg<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  final bool expand;
  final Color Function(T)? colorOf;
  final bool Function(T)? enabled;
  const Seg({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.expand = false,
    this.colorOf,
    this.enabled,
  });

  @override
  Widget build(BuildContext context) {
    final cells = <Widget>[];
    for (final (i, (v, label)) in options.indexed) {
      final on = v == value;
      final can = enabled?.call(v) ?? true;
      final color = colorOf?.call(v) ?? (on ? P.accent : P.text);
      final cell = Semantics(
        selected: on,
        button: true,
        child: InkWell(
          onTap: can ? () => onChanged(v) : null,
          child: Container(
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(horizontal: expand ? 4 : 12, vertical: 8),
            decoration: BoxDecoration(
              border: Border(left: i == 0 ? BorderSide.none : const BorderSide(color: P.divider)),
              color: on ? color.withValues(alpha: 0.08) : null,
            ),
            foregroundDecoration: on ? BoxDecoration(border: Border.all(color: color, width: 1.2)) : null,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: body(13, color: can ? color : P.n600),
            ),
          ),
        ),
      );
      cells.add(expand ? Expanded(child: cell) : cell);
    }
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: P.divider),
        borderRadius: BorderRadius.circular(P.radius),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, children: cells),
      ),
    );
  }
}

/// A round toggle chip ("Moderate", "Weeknights", a debate format).
class PillChip extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback? onTap;
  final bool check;
  final double size;
  const PillChip(this.label, {super.key, required this.on, required this.onTap, this.check = false, this.size = 13});

  @override
  Widget build(BuildContext context) {
    final fg = on ? P.a300 : P.n300;
    return Semantics(
      selected: on,
      button: true,
      child: Material(
        color: on ? P.a900 : Colors.transparent,
        shape: StadiumBorder(side: BorderSide(color: on ? P.accent : P.divider)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: size < 13 ? 10 : 12, vertical: size < 13 ? 6 : 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (check) ...[
                  Icon(on ? PhosphorIconsFill.checkCircle : PhosphorIconsRegular.plus, size: 14, color: fg),
                  const SizedBox(width: 6),
                ],
                Text(label, style: body(size, color: fg)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A person's photo, or their initials on a colour that is always theirs.
class Avatar extends StatelessWidget {
  final String id;
  final String initials;
  final String? url;
  final double size;
  final Color? color;
  final Border? border;
  const Avatar({
    super.key,
    required this.id,
    required this.initials,
    this.url,
    this.size = 32,
    this.color,
    this.border,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color ?? P.avatarFor(id),
      border: border,
      image: url == null ? null : DecorationImage(image: NetworkImage(url!), fit: BoxFit.cover),
    ),
    child: url != null
        ? null
        : Text(
            initials,
            style: body(size * 0.34, color: P.n100, weight: FontWeight.w600),
          ),
  );
}

/// The brand line and title at the top of each tab.
class BrandHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const BrandHeader(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [const GavelMark(size: 52), const SizedBox(width: 8), const Kicker('The Gavel')]),
            const SizedBox(height: 4),
            Text(title, style: heading(25)),
          ],
        ),
      ),
      ?trailing,
    ],
  );
}

/// The Gavel's shield.
class GavelMark extends StatelessWidget {
  final double size;
  const GavelMark({super.key, this.size = 48});

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/images/gavel-icon.png',
    width: size,
    height: size,
    fit: BoxFit.contain,
    semanticLabel: 'The Gavel',
  );
}

/// A community role's mark, the ones The Arena uses: the moderator's shield
/// (a picture, in its own colours) and the judge's gold gavel.
class RoleIcon extends StatelessWidget {
  final bool moderator;
  final double size;
  const RoleIcon({super.key, required this.moderator, this.size = 24});

  @override
  Widget build(BuildContext context) => moderator
      ? Image.asset('assets/images/moderator_shield.png', width: size, height: size)
      : Icon(Icons.gavel, size: size, color: const Color(0xFFFFC107));
}

/// A cream card with the hairline edge.
class SurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  const SurfaceCard({super.key, required this.child, this.padding = const EdgeInsets.all(12), this.onTap});

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(color: P.surface, borderRadius: BorderRadius.circular(P.radius), boxShadow: P.shadowSm),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(P.radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

/// The on/off switch: an outlined track with a round knob.
class PaperSwitch extends StatelessWidget {
  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;
  const PaperSwitch({super.key, required this.value, required this.label, required this.onChanged});

  @override
  Widget build(BuildContext context) => Semantics(
    toggled: value,
    label: label,
    child: GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 46,
        height: 28,
        padding: const EdgeInsets.all(2),
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: value ? P.accent : P.divider),
          color: value ? P.a900 : Colors.transparent,
        ),
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(shape: BoxShape.circle, color: value ? P.accent : P.n600),
        ),
      ),
    ),
  );
}

/// A labelled form field.
class Field extends StatelessWidget {
  final String label;
  final Widget child;
  const Field(this.label, {super.key, required this.child});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: body(12, color: P.n300)),
      const SizedBox(height: 5),
      child,
    ],
  );
}

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String clockTime(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
}

/// "Sat, Dec 5 · 7:00 PM"
String whenLabel(DateTime t) => '${_days[t.weekday - 1]}, ${_months[t.month - 1]} ${t.day} · ${clockTime(t)}';

/// "12m", "3h", "Yesterday", "Dec 5"
String agoLabel(DateTime t, {DateTime? now}) {
  final d = (now ?? DateTime.now()).difference(t);
  if (d.inMinutes < 1) return 'now';
  if (d.inMinutes < 60) return '${d.inMinutes}m';
  if (d.inHours < 24) return '${d.inHours}h';
  if (d.inHours < 48) return 'Yesterday';
  return '${_months[t.month - 1]} ${t.day}';
}

/// "0:08"
String secondsLabel(num s) {
  final n = s.round().clamp(1, 5999);
  return '${n ~/ 60}:${(n % 60).toString().padLeft(2, '0')}';
}
