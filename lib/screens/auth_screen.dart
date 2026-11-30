import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/safety.dart';
import '../theme.dart';
import '../widgets/paper.dart';
import '../widgets/social_sign_in_buttons.dart';
import 'birth_date_screen.dart';
import '../widgets/icons.dart';

enum _Mode { signIn, signUp, forgot, sent }

/// Sign in, create an account, or reset a password. The account is the same
/// one The Arena uses.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  var _mode = _Mode.signIn;
  var _tried = false;
  var _busy = false;
  var _hidden = true;
  DateTime? _birth;

  GoTrueClient get _auth => Supabase.instance.client.auth;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  bool get _emailBad => !RegExp(r'^\S+@\S+\.\S+$').hasMatch(_email.text.trim());
  bool get _passwordBad => _password.text.length < 6;
  bool get _nameBad => _name.text.trim().length < 2;
  bool get _birthBad => _birth == null || ageOn(_birth!, DateTime.now()) < Safety.minimumAge;

  void _go(_Mode m) => setState(() {
    _mode = m;
    _tried = false;
    _password.clear();
    _code.clear();
  });

  Future<void> _run(Future<void> Function() work) async {
    setState(() => _busy = true);
    try {
      await work();
    } catch (e) {
      if (mounted) toast(context, errorText(e), good: false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signIn() async {
    if (_emailBad || _passwordBad) return setState(() => _tried = true);
    await _run(() async {
      try {
        await _auth.signInWithPassword(email: _email.text.trim(), password: _password.text);
        TextInput.finishAutofillContext();
      } on AuthException catch (e) {
        if (e.code != 'invalid_credentials') rethrow;
        if (mounted) {
          toast(
            context,
            "That email and password don't match. It's the same password as The Arena. Tap Forgot password to set a new one.",
            good: false,
          );
        }
      }
    });
  }

  Future<void> _signUp() async {
    if (_emailBad || _passwordBad || _nameBad || _birthBad) return setState(() => _tried = true);
    await _run(() async {
      final allowed = await Supabase.instance.client
          .rpc('check_name_allowed', params: {'name': _name.text.trim()})
          .catchError((_) => true);
      if (allowed != true) {
        if (mounted) toast(context, "That name isn't allowed. Choose another.", good: false);
        return;
      }
      final res = await _auth.signUp(
        email: _email.text.trim(),
        password: _password.text,
        data: {'display_name': _name.text.trim(), 'birth_date': isoDay(_birth!)},
      );
      if (!mounted || res.session != null) return;
      // An email that already has an account (from The Arena or here) comes
      // back with no identities, and no email is sent: say so.
      if (res.user?.identities?.isEmpty ?? false) {
        toast(context, 'That email already has an account. Sign in with your Arena password.', good: false);
      } else {
        toast(context, 'Check your email to confirm your account, then sign in.');
      }
      _go(_Mode.signIn);
    });
  }

  Future<void> _sendCode() async {
    if (_emailBad) return setState(() => _tried = true);
    await _run(() async {
      await _auth.resetPasswordForEmail(_email.text.trim());
      if (mounted) _go(_Mode.sent);
    });
  }

  Future<void> _setPassword() async {
    if (_code.text.trim().length < 6 || _passwordBad) return setState(() => _tried = true);
    await _run(() async {
      await _auth.verifyOTP(type: OtpType.recovery, email: _email.text.trim(), token: _code.text.trim());
      await _auth.updateUser(UserAttributes(password: _password.text));
    });
  }

  Future<void> _pickBirth() async {
    final picked = await pickBirthDate(context, _birth);
    if (picked != null) setState(() => _birth = picked);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Paper(
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          child: AutofillGroup(
            child: switch (_mode) {
              _Mode.signIn => _signInView(),
              _Mode.signUp => _signUpView(),
              _Mode.forgot => _forgotView(),
              _Mode.sent => _sentView(),
            },
          ),
        ),
      ),
    ),
  );

  Widget _error(bool show, String text) => show
      ? Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(text, style: body(12, color: P.s300)),
        )
      : const SizedBox.shrink();

  Widget _emailField() => Field(
    'Email',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          autofillHints: const [AutofillHints.email],
          style: body(14),
          decoration: const InputDecoration(hintText: 'you@example.com'),
          onChanged: (_) => _tried ? setState(() {}) : null,
        ),
        _error(_tried && _emailBad, 'Enter a valid email address.'),
      ],
    ),
  );

  Widget _passwordField(String label, String hint) => Field(
    label,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _password,
          obscureText: _hidden,
          autocorrect: false,
          enableSuggestions: false,
          autofillHints: [_mode == _Mode.signIn ? AutofillHints.password : AutofillHints.newPassword],
          style: body(14),
          decoration: InputDecoration(
            hintText: hint,
            suffixIcon: IconButton(
              onPressed: () => setState(() => _hidden = !_hidden),
              tooltip: _hidden ? 'Show password' : 'Hide password',
              icon: Icon(_hidden ? PhosphorIconsRegular.eye : PhosphorIconsRegular.eyeSlash, size: 18, color: P.n400),
            ),
          ),
          onChanged: (_) => _tried ? setState(() {}) : null,
          onSubmitted: (_) => _mode == _Mode.signIn ? _signIn() : null,
        ),
        _error(_tried && _passwordBad, 'Password must be at least 6 characters.'),
      ],
    ),
  );

  Widget _switchLine(String lead, String action, _Mode to) => Row(
    children: [
      Text(lead, style: body(13, color: P.n400)),
      const SizedBox(width: 4),
      Btn(action, kind: BtnKind.ghost, height: 36, onTap: () => _go(to)),
    ],
  );

  Widget _back() => Align(
    alignment: Alignment.centerLeft,
    child: Transform.translate(
      offset: const Offset(-8, 0),
      child: IconBtn(PhosphorIconsRegular.caretLeft, tooltip: 'Back', onTap: () => _go(_Mode.signIn)),
    ),
  );

  Widget _signInView() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 30),
      const _HeroPhoto(),
      const SizedBox(height: 26),
      Text('The Gavel', style: heading(38)),
      const SizedBox(height: 4),
      Text('Set up debates. Find moderators and judges.', style: body(14, color: P.n400)),
      const SizedBox(height: 24),
      _emailField(),
      const SizedBox(height: 14),
      _passwordField('Password', '••••••••'),
      Btn('Forgot password?', kind: BtnKind.ghost, height: 40, onTap: () => _go(_Mode.forgot)),
      const SizedBox(height: 4),
      Btn('Sign in', block: true, busy: _busy, onTap: _signIn),
      const SocialSignInButtons(),
      const SizedBox(height: 8),
      _switchLine('New here?', 'Create an account', _Mode.signUp),
      const SizedBox(height: 8),
      Text('One account for The Gavel and The Arena.', style: body(12, color: P.n500)),
    ],
  );

  Widget _signUpView() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _back(),
      const SizedBox(height: 8),
      const GavelMark(size: 72),
      const SizedBox(height: 14),
      Text('Create your account', style: heading(25)),
      const SizedBox(height: 4),
      Text(
        'Join debates. Once you’re in, you can sign up to moderate or judge under People.',
        style: body(14, color: P.n400),
      ),
      const SizedBox(height: 14),
      Field(
        'Name',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              maxLength: 32,
              style: body(14),
              decoration: const InputDecoration(hintText: 'Full name', counterText: ''),
              onChanged: (_) => _tried ? setState(() {}) : null,
            ),
            _error(_tried && _nameBad, 'Enter your name.'),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _emailField(),
      const SizedBox(height: 14),
      _passwordField('Password', 'At least 6 characters'),
      const SizedBox(height: 14),
      Field(
        'Date of birth',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BirthDateField(value: _birth, onTap: _pickBirth),
            _error(
              _tried && _birthBad,
              _birth == null ? 'Enter your date of birth.' : 'You need to be 13 or older to join.',
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Btn('Create account', block: true, busy: _busy, onTap: _signUp),
      const SocialSignInButtons(),
      const SizedBox(height: 10),
      Text.rich(
        TextSpan(
          style: body(12, color: P.n500),
          children: [
            const TextSpan(text: 'By creating an account you agree to the '),
            _link('Terms', termsUrl),
            const TextSpan(text: ' and '),
            _link('Privacy Policy', privacyUrl),
            const TextSpan(text: '.'),
          ],
        ),
      ),
      const SizedBox(height: 4),
      _switchLine('Already have an account?', 'Sign in', _Mode.signIn),
    ],
  );

  TextSpan _link(String text, String url) => TextSpan(
    text: text,
    style: const TextStyle(color: P.accent, decoration: TextDecoration.underline),
    recognizer: TapGestureRecognizer()..onTap = () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
  );

  Widget _forgotView() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _back(),
      const SizedBox(height: 8),
      const GavelMark(size: 72),
      const SizedBox(height: 14),
      Text('Reset your password', style: heading(25)),
      const SizedBox(height: 4),
      Text("Enter the email on your account and we'll send you a code.", style: body(14, color: P.n400)),
      const SizedBox(height: 14),
      _emailField(),
      const SizedBox(height: 14),
      Btn('Send code', block: true, busy: _busy, onTap: _sendCode),
    ],
  );

  Widget _sentView() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 56),
      Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: P.accent),
          boxShadow: [BoxShadow(color: P.accent.withValues(alpha: 0.3), blurRadius: 24)],
          color: P.bg,
        ),
        child: const Icon(PhosphorIconsRegular.envelopeSimple, color: P.accent, size: 26),
      ),
      const SizedBox(height: 14),
      Text('Check your email', style: heading(25)),
      const SizedBox(height: 4),
      Text(
        "If there's an account for ${_email.text.trim()}, a code is on its way. Enter it with a new password.",
        style: body(14, color: P.n400),
      ),
      const SizedBox(height: 14),
      Field(
        'Code',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              style: mono(16, spacing: 3),
              decoration: const InputDecoration(hintText: '000000'),
            ),
            _error(_tried && _code.text.trim().length < 6, 'Enter the code from the email.'),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _passwordField('New password', 'At least 6 characters'),
      const SizedBox(height: 14),
      Btn('Set new password', block: true, busy: _busy, onTap: _setPassword),
      const SizedBox(height: 4),
      Row(
        children: [
          Btn('Resend code', kind: BtnKind.ghost, height: 40, onTap: _busy ? null : _sendCode),
          const SizedBox(width: 12),
          Btn('Back to sign in', kind: BtnKind.ghost, height: 40, onTap: () => _go(_Mode.signIn)),
        ],
      ),
    ],
  );
}

/// The gavel photograph, taped to the page at a slight angle.
class _HeroPhoto extends StatelessWidget {
  const _HeroPhoto();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 6),
    child: Transform.rotate(
      angle: -0.052,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Container(
            width: 190,
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 26),
            decoration: const BoxDecoration(color: P.surface, boxShadow: P.shadowMd),
            child: AspectRatio(
              aspectRatio: 1,
              child: Image.asset('assets/images/gavel-hero.jpg', fit: BoxFit.cover, semanticLabel: 'The Gavel'),
            ),
          ),
          Positioned(
            top: -10,
            child: Transform.rotate(
              angle: 0.035,
              child: Container(width: 70, height: 20, color: P.s800.withValues(alpha: 0.7)),
            ),
          ),
        ],
      ),
    ),
  );
}
