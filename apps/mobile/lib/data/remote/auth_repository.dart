import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart'
    show VoidCallback, debugPrint, kDebugMode;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/env.dart';
import 'supabase_client.dart';
import '../../l10n/strings.dart';

/// Phone-OTP and Google sign-in against Supabase Auth.
///
/// Every method is a no-op returning `false` when no backend is configured, so
/// the onboarding screens keep working on mock data.
abstract final class AuthRepo {
  static bool get enabled => Api.isReady;

  static Session? get session => enabled ? Api.auth.currentSession : null;

  static bool get isSignedIn => session != null;

  static Stream<AuthState> get changes => Api.auth.onAuthStateChange;

  /// Normalises "98765 43210" to the E.164 form Supabase expects.
  static String normalisePhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    final last10 = digits.length > 10
        ? digits.substring(digits.length - 10)
        : digits;
    return '+91$last10';
  }

  /// Step 1 of phone sign-in: send the six-digit code.
  /// Sends the WhatsApp code. [createUser] false ("Log in") refuses numbers
  /// with no account; true ("Create account") makes the account, but only once
  /// the code is verified.
  static Future<({bool ok, String? error})> sendOtp(
    String phone, {
    bool createUser = true,
  }) async {
    if (!enabled) return (ok: true, error: null);
    try {
      await Api.auth.signInWithOtp(
        phone: normalisePhone(phone),
        shouldCreateUser: createUser,
      );
      return (ok: true, error: null);
    } on AuthException catch (e) {
      return (ok: false, error: _otpMessage(e));
    } catch (_) {
      return (ok: false, error: tx.otpSendFailed);
    }
  }

  /// Step 2: exchange the code for a session.
  static Future<({bool ok, String? error})> verifyOtp(
    String phone,
    String code,
  ) async {
    if (!enabled) return (ok: true, error: null);
    try {
      await Api.auth.verifyOTP(
        phone: normalisePhone(phone),
        token: code,
        type: OtpType.sms,
      );
      return (ok: true, error: null);
    } on AuthException catch (e) {
      return (ok: false, error: _otpMessage(e));
    } catch (_) {
      return (ok: false, error: tx.otpWrong);
    }
  }

  /// Plain words for the errors students can actually hit. The WhatsApp hook's
  /// own messages (wait a minute, too many codes, not on WhatsApp) pass through.
  static String _otpMessage(AuthException e) {
    switch (e.code) {
      case 'otp_expired':
      case 'invalid_otp':
        return tx.otpWrongOrExpired;
      case 'over_sms_send_rate_limit':
      case 'over_request_rate_limit':
        return tx.otpWaitMinute;
      case 'otp_disabled':
      case 'signup_disabled':
        return tx.noAccountForNumber;
      case 'phone_provider_disabled':
      case 'sms_send_failed':
        return e.message.isNotEmpty && e.code == 'sms_send_failed'
            ? e.message
            : tx.whatsappNotReady;
    }
    return e.message.isNotEmpty ? e.message : tx.otpSendFailed;
  }

  static bool _googleReady = false;

  /// Google sign-in inside the app — no browser.
  ///
  /// Android shows its own account sheet (Credential Manager) over the app;
  /// the chosen account's ID token goes straight to Supabase with
  /// `signInWithIdToken`, which creates the session. A random nonce, hashed
  /// for Google and raw for Supabase, stops a captured token being replayed.
  ///
  /// Needs, in the Google Cloud project that owns [Env.googleWebClientId], an
  /// **Android** OAuth client for `in.akhandbharatacademy.app` with the
  /// SHA-1 of the signing key (docs/RELEASE.md). Without it Google answers
  /// with a configuration error, reported here as one.
  ///
  /// `cancelled` is true when Google reports a cancellation; `error` then
  /// carries Google's reason when it gave one (often a setup problem).
  ///
  /// [onAccountChosen] runs once the student has picked an account and the
  /// sheet has closed, while the session is still being created, so the
  /// screen can show progress instead of looking stuck.
  static Future<({bool ok, bool cancelled, String? error})> signInWithGoogle({
    VoidCallback? onAccountChosen,
  }) async {
    if (!enabled) return (ok: true, cancelled: false, error: null);

    final rawNonce = _randomNonce();
    final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();

    try {
      final google = GoogleSignIn.instance;
      // The nonce is fixed at initialize, so re-initialise for every attempt.
      if (_googleReady) await google.signOut();
      await google.initialize(
        serverClientId: Env.googleWebClientId,
        nonce: hashedNonce,
      );
      _googleReady = true;

      final account = await google.authenticate();
      onAccountChosen?.call();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        return (
          ok: false,
          cancelled: false,
          error: 'Google did not return an ID token.',
        );
      }

      await Api.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        nonce: rawNonce,
      );
      return (ok: true, cancelled: false, error: null);
    } on GoogleSignInException catch (e) {
      // Visible in `adb logcat` on a release build too, for diagnosing setup.
      debugPrint('Google sign-in: ${e.code.name} ${e.description ?? ''}');
      return switch (e.code) {
        // Credential Manager also reports setup problems (no Android OAuth
        // client for this package + signing key, no Google account on the
        // phone) as a cancellation, so the reason is passed on.
        GoogleSignInExceptionCode.canceled ||
        GoogleSignInExceptionCode.interrupted => (
          ok: false,
          cancelled: true,
          error: e.description,
        ),
        GoogleSignInExceptionCode.clientConfigurationError ||
        GoogleSignInExceptionCode.providerConfigurationError => (
          ok: false,
          cancelled: false,
          error:
              'Google sign-in is not set up for this app build yet. '
              'Please use your mobile number for now.',
        ),
        _ => (
          ok: false,
          cancelled: false,
          error: e.description ?? 'Google sign-in failed.',
        ),
      };
    } on AuthException catch (e) {
      return (ok: false, cancelled: false, error: e.message);
    } catch (e) {
      return (ok: false, cancelled: false, error: e.toString());
    }
  }

  /// Google sign-in through the browser, for phones where the in-app sheet
  /// fails. Returns whether the browser opened; the session arrives later on
  /// [changes], through the login-callback link in AndroidManifest.xml. That
  /// link must be in Supabase → Authentication → URL Configuration →
  /// Redirect URLs, or the browser ends on the website instead.
  static Future<bool> openGoogleInBrowser() async {
    if (!enabled) return false;
    try {
      return await Api.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: 'in.akhandbharatacademy.app://login-callback',
        authScreenLaunchMode: LaunchMode.externalApplication,
        queryParams: {'prompt': 'select_account'},
      );
    } catch (e) {
      debugPrint('Google browser sign-in: $e');
      return false;
    }
  }

  /// Email + password sign-in for accounts made by the academy, such as the
  /// Google Play review account. Students sign in with Google; there is no
  /// sign-up here, so this only opens accounts that already exist.
  static Future<({bool ok, String? error})> signInWithEmail(
    String email,
    String password,
  ) async {
    if (!enabled) return (ok: true, error: null);
    try {
      await Api.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      return (ok: true, error: null);
    } on AuthException catch (e) {
      return (
        ok: false,
        error: e.code == 'invalid_credentials'
            ? 'Wrong email or password.'
            : e.message,
      );
    } catch (e) {
      return (ok: false, error: e.toString());
    }
  }

  static String _randomNonce([int length = 32]) {
    const chars =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(
      length,
      (_) => chars[random.nextInt(chars.length)],
    ).join();
  }

  /// Signs in as the seeded demo student with email + password, skipping the
  /// SMS OTP. Returns ok without doing anything on mock data, where the caller
  /// fakes a session itself.
  ///
  /// Debug builds only, deliberately: this is a way around authentication, and
  /// a release build on a student's phone must not carry one.
  static Future<({bool ok, String? error})> quickLogin() async {
    if (!enabled) return (ok: true, error: null);

    if (!kDebugMode) {
      return (ok: false, error: 'Quick login is off in release builds.');
    }
    if (!Env.hasDemoLogin) {
      return (
        ok: false,
        error: 'Build with --dart-define=DEMO_EMAIL and DEMO_PASSWORD first.',
      );
    }

    try {
      await Api.auth.signInWithPassword(
        email: Env.demoEmail,
        password: Env.demoPassword,
      );
      return (ok: true, error: null);
    } on AuthException catch (e) {
      return (ok: false, error: e.message);
    } catch (e) {
      return (ok: false, error: e.toString());
    }
  }

  static Future<void> signOut() async {
    if (!enabled) return;
    await Api.auth.signOut();
    // Forget the Google account too, so the next sign-in offers the picker
    // instead of silently reusing it.
    if (_googleReady) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
  }
}
