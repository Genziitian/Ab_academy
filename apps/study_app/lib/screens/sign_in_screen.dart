import 'package:flutter/material.dart';

import '../config.dart';
import '../data/auth.dart';
import '../theme.dart';
import '../widgets/links.dart';

/// Sign in or create an account with email and password.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _creating = false;
  bool _busy = false;
  bool _showPassword = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final email = _email.text.trim();

    if (_creating) {
      final r = await Auth.signUp(name: _name.text, email: email, password: _password.text);
      if (!mounted) return;
      setState(() => _busy = false);
      if (!r.ok) return snack(context, r.error!);
      if (r.needsCode) _openCode(email);
      return;
    }

    final r = await Auth.signIn(email, _password.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.ok) return;
    if (r.error == Auth.notConfirmed) {
      await Auth.resendConfirmation(email);
      if (mounted) _openCode(email);
      return;
    }
    snack(context, r.error!);
  }

  void _openCode(String email) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ConfirmEmailScreen(email: email)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(16)),
                  child: const Icon(Icons.school_outlined, color: Colors.white, size: 28),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                Config.appName,
                style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: C.ink),
              ),
              const SizedBox(height: 8),
              const Text(
                'Recorded courses you can watch at your own pace. Try free preview lessons, buy a course once and keep it.',
                style: TextStyle(fontSize: 16, height: 1.5, color: C.ink2),
              ),
              const SizedBox(height: 28),
              Text(
                _creating ? 'Create your account' : 'Sign in',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 14),
              if (_creating) ...[
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Your name'),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your name.' : null,
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                autocorrect: false,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (v) => Auth.checkEmail(v ?? ''),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                obscureText: !_showPassword,
                autofillHints: [_creating ? AutofillHints.newPassword : AutofillHints.password],
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  helperText: _creating ? 'At least ${Auth.minPassword} characters' : null,
                  suffixIcon: IconButton(
                    tooltip: _showPassword ? 'Hide password' : 'Show password',
                    icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                    onPressed: () => setState(() => _showPassword = !_showPassword),
                  ),
                ),
                validator: (v) => _creating
                    ? Auth.checkPassword(v ?? '')
                    : ((v ?? '').isEmpty ? 'Enter your password.' : null),
              ),
              if (!_creating)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => ResetPasswordScreen(email: _email.text.trim())),
                    ),
                    child: const Text('Forgot password?'),
                  ),
                )
              else
                const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(
                  _busy
                      ? 'Please wait…'
                      : _creating
                      ? 'Create account'
                      : 'Sign in',
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy ? null : () => setState(() => _creating = !_creating),
                child: Text(_creating ? 'I already have an account' : 'New here? Create an account'),
              ),
              const SizedBox(height: 12),
              Text(
                _creating
                    ? 'By creating an account you agree to how we handle your data, described in our Privacy Policy.'
                    : 'Your data is handled as described in our Privacy Policy.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12.5, color: C.ink3, height: 1.4),
              ),
              TextButton(
                onPressed: () => openPrivacyPolicy(context),
                child: const Text('Read the Privacy Policy'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Six-digit code field shared by email confirmation and password reset.
class _CodeField extends StatelessWidget {
  const _CodeField({required this.controller});
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    keyboardType: TextInputType.number,
    autofillHints: const [AutofillHints.oneTimeCode],
    maxLength: 8,
    decoration: const InputDecoration(labelText: 'Code from the email', counterText: ''),
    validator: (v) =>
        RegExp(r'^\d{6,8}$').hasMatch((v ?? '').trim()) ? null : 'Enter the code from the email.',
  );
}

/// After sign-up: type the code from the confirmation email.
class ConfirmEmailScreen extends StatefulWidget {
  const ConfirmEmailScreen({super.key, required this.email});
  final String email;

  @override
  State<ConfirmEmailScreen> createState() => _ConfirmEmailScreenState();
}

class _ConfirmEmailScreenState extends State<ConfirmEmailScreen> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final r = await Auth.confirmEmail(widget.email, _code.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) return snack(context, r.error!);
    // Confirming signs the person in; the app switches to the courses.
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _resend() async {
    final r = await Auth.resendConfirmation(widget.email);
    if (mounted) snack(context, r.ok ? 'A new code is on its way.' : r.error!);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Confirm your email')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            Text(
              'We sent a code to ${widget.email}. Enter it to finish creating your account.',
              style: const TextStyle(fontSize: 15, height: 1.5, color: C.ink2),
            ),
            const SizedBox(height: 4),
            const Text(
              "Can't find it? Check your spam folder. If this email already has an account, go back and sign in.",
              style: TextStyle(fontSize: 13, color: C.ink3),
            ),
            const SizedBox(height: 16),
            _CodeField(controller: _code),
            const SizedBox(height: 16),
            FilledButton(onPressed: _busy ? null : _confirm, child: Text(_busy ? 'Checking…' : 'Confirm')),
            TextButton(onPressed: _resend, child: const Text('Send a new code')),
          ],
        ),
      ),
    );
  }
}

/// Forgot password: get a code by email, then set a new password.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, this.email = ''});
  final String email;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _sent = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final r = _sent
        ? await Auth.resetPassword(_email.text, _code.text, _password.text)
        : await Auth.sendResetCode(_email.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) return snack(context, r.error!);
    if (!_sent) {
      // Shown whether or not the address has an account, so the screen does
      // not reveal who is registered.
      setState(() => _sent = true);
      snack(context, 'If an account uses this email, a code is on its way.');
      return;
    }
    snack(context, 'Password changed. You are signed in.');
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reset password')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            Text(
              _sent
                  ? 'Enter the code we emailed you and choose a new password.'
                  : "Enter your account's email and we'll send you a code.",
              style: const TextStyle(fontSize: 15, height: 1.5, color: C.ink2),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              enabled: !_sent,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Email'),
              validator: (v) => Auth.checkEmail(v ?? ''),
            ),
            if (_sent) ...[
              const SizedBox(height: 12),
              _CodeField(controller: _code),
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                obscureText: true,
                autofillHints: const [AutofillHints.newPassword],
                decoration: InputDecoration(
                  labelText: 'New password',
                  helperText: 'At least ${Auth.minPassword} characters',
                ),
                validator: (v) => Auth.checkPassword(v ?? ''),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(
                _busy
                    ? 'Please wait…'
                    : _sent
                    ? 'Set new password'
                    : 'Send code',
              ),
            ),
            if (_sent)
              TextButton(
                onPressed: _busy ? null : () => setState(() => _sent = false),
                child: const Text('Send a new code'),
              ),
          ],
        ),
      ),
    );
  }
}
