import 'dart:math';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/social_sign_in.dart';
import '../theme.dart';
import 'paper.dart';

/// "or", then round Apple (iOS) and Google icon buttons, outlined like the
/// Sign in button. Signing in swaps to the age gate in main.dart.
class SocialSignInButtons extends StatefulWidget {
  const SocialSignInButtons({super.key});

  @override
  State<SocialSignInButtons> createState() => _SocialSignInButtonsState();
}

class _SocialSignInButtonsState extends State<SocialSignInButtons> {
  String? _busy;

  Future<void> _go(String which, Future<bool> Function() signIn) async {
    if (_busy != null) return;
    setState(() => _busy = which);
    try {
      await signIn();
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message, good: false);
    } catch (_) {
      if (mounted) toast(context, "Couldn't sign in with $which. Try again.", good: false);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 14),
      Row(
        children: [
          const Expanded(child: Divider(color: P.divider)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text('or', style: body(13, color: P.n500)),
          ),
          const Expanded(child: Divider(color: P.divider)),
        ],
      ),
      const SizedBox(height: 14),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (SocialSignIn.appleOffered) ...[
            _RoundSignIn(
              label: 'Continue with Apple',
              icon: const Icon(Icons.apple, color: P.accent, size: 26),
              busy: _busy == 'Apple',
              onTap: () => _go('Apple', SocialSignIn.apple),
            ),
            const SizedBox(width: 20),
          ],
          _RoundSignIn(
            label: 'Continue with Google',
            icon: const SizedBox.square(dimension: 22, child: CustomPaint(painter: _GoogleG())),
            busy: _busy == 'Google',
            onTap: () => _go('Google', SocialSignIn.google),
          ),
        ],
      ),
    ],
  );
}

/// A round icon button outlined like the Sign in button; [label] is its name
/// for screen readers and its tooltip.
class _RoundSignIn extends StatelessWidget {
  final String label;
  final Widget icon;
  final bool busy;
  final VoidCallback onTap;
  const _RoundSignIn({required this.label, required this.icon, required this.busy, required this.onTap});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(side: BorderSide(color: P.accent)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: busy ? null : onTap,
          splashColor: P.accent.withValues(alpha: 0.12),
          highlightColor: P.accent.withValues(alpha: 0.08),
          child: SizedBox.square(
            dimension: 54,
            child: Center(
              child: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 1.5, color: P.accent),
                    )
                  : icon,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Google's four-colour G.
class _GoogleG extends CustomPainter {
  const _GoogleG();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = s * 0.2;
    final rect = Rect.fromCircle(center: Offset(s / 2, s / 2), radius: (s - stroke) / 2);
    Paint arc(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    double d(double deg) => deg * pi / 180;
    canvas.drawArc(rect, d(0), d(45), false, arc(const Color(0xFF4285F4)));
    canvas.drawArc(rect, d(45), d(105), false, arc(const Color(0xFF34A853)));
    canvas.drawArc(rect, d(150), d(60), false, arc(const Color(0xFFFBBC05)));
    canvas.drawArc(rect, d(210), d(105), false, arc(const Color(0xFFEA4335)));
    canvas.drawRect(Rect.fromLTWH(s / 2, s / 2 - stroke / 2, s / 2, stroke), Paint()..color = const Color(0xFF4285F4));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
