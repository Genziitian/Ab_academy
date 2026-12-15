import 'package:supabase_flutter/supabase_flutter.dart';

import 'api.dart';

typedef AuthResult = ({bool ok, String? error});

/// Email + password accounts through Supabase Auth.
///
/// Confirming an email and resetting a password both use the six-digit code
/// in Supabase's emails, typed into the app, so nothing depends on a link
/// opening the app. The "Confirm signup" and "Reset password" email
/// templates must include `{{ .Token }}` (see README).
abstract final class Auth {
  static const minPassword = 8;

  static String? checkEmail(String email) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim()) ? null : 'Enter a valid email address.';

  static String? checkPassword(String password) =>
      password.length < minPassword ? 'Use at least $minPassword characters.' : null;

  static Future<AuthResult> signIn(String email, String password) => _run(() async {
    await db.auth.signInWithPassword(email: email.trim(), password: password);
  });

  /// Creates the account. `needsCode` is true when Supabase wants the email
  /// confirmed first (the usual case); the code is on its way.
  static Future<({bool ok, bool needsCode, String? error})> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final res = await db.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'full_name': name.trim()},
      );
      // Supabase answers an already-registered email with a user that has no
      // identities, so it does not reveal who has an account; the person
      // gets a code only if the address is theirs and unconfirmed.
      return (ok: true, needsCode: res.session == null, error: null);
    } on AuthException catch (e) {
      return (ok: false, needsCode: false, error: _message(e));
    } catch (_) {
      return (ok: false, needsCode: false, error: _offline);
    }
  }

  static Future<AuthResult> confirmEmail(String email, String code) => _run(() async {
    await db.auth.verifyOTP(email: email.trim(), token: code.trim(), type: OtpType.email);
  });

  static Future<AuthResult> resendConfirmation(String email) => _run(() async {
    await db.auth.resend(email: email.trim(), type: OtpType.signup);
  });

  static Future<AuthResult> sendResetCode(String email) => _run(() async {
    await db.auth.resetPasswordForEmail(email.trim());
  });

  /// Checks the reset code (which signs the person in) and sets the new
  /// password.
  static Future<AuthResult> resetPassword(String email, String code, String newPassword) => _run(() async {
    await db.auth.verifyOTP(email: email.trim(), token: code.trim(), type: OtpType.recovery);
    await db.auth.updateUser(UserAttributes(password: newPassword));
  });

  static Future<void> signOut() => db.auth.signOut();

  /// The sign-in error for an account whose email is not confirmed yet.
  static const notConfirmed = 'Confirm your email first: enter the code we sent you.';

  static const _offline = 'No connection. Check your internet and try again.';

  static Future<AuthResult> _run(Future<void> Function() action) async {
    try {
      await action();
      return (ok: true, error: null);
    } on AuthException catch (e) {
      return (ok: false, error: _message(e));
    } catch (_) {
      return (ok: false, error: _offline);
    }
  }

  static String _message(AuthException e) => switch (e.code) {
    'invalid_credentials' => 'Wrong email or password.',
    'email_not_confirmed' => notConfirmed,
    'otp_expired' => 'That code is wrong or has expired. Ask for a new one.',
    'weak_password' => 'Choose a stronger password.',
    'same_password' => 'Choose a password different from your old one.',
    'over_email_send_rate_limit' ||
    'over_request_rate_limit' => 'Too many attempts. Wait a minute and try again.',
    'signup_disabled' => 'New accounts are not open right now.',
    _ => e.message,
  };
}
