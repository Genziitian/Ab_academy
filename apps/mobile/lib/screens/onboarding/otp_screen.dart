import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../data/providers/app_providers.dart';
import '../../data/remote/auth_repository.dart';
import '../../router/app_router.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/app_theme.dart';
import '../../widgets/buttons.dart';
import '../../l10n/strings.dart';

/// 03 · "Check your WhatsApp": the 6-digit code. The six boxes mirror a
/// hidden text field, so the keyboard, autofill and paste all work. A new
/// code can be asked for after a minute; the server allows 3 codes an hour.
class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key});

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  static const _resendSeconds = 60;

  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  bool _verifying = false;

  /// Shown under the boxes when the code is wrong or has expired.
  String? _error;
  Timer? _timer;
  int _secondsLeft = _resendSeconds;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _secondsLeft = _resendSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      if (_secondsLeft <= 1) {
        timer.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  Future<void> _resend(String phone) async {
    _startCountdown();
    final result = await AuthRepo.sendOtp(
      phone,
      createUser: ref.read(onboardingProvider).signup,
    );
    if (!mounted) return;
    if (!result.ok) {
      _timer?.cancel();
      setState(() => _secondsLeft = 0);
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? tx.otpResentTo(phone)
              : result.error ?? tx.otpResendFailed,
        ),
      ),
    );
  }

  /// Verifies the code with Supabase Auth, then loads the real profile. On
  /// mock data AuthRepo returns ok without a network call, so the flow still
  /// reaches the setup screens.
  Future<void> _verify(String phone, String code) async {
    if (_verifying) return;
    setState(() => _verifying = true);

    final result = await AuthRepo.verifyOtp(phone, code);

    if (!mounted) return;
    setState(() => _verifying = false);

    if (!result.ok) {
      HapticFeedback.heavyImpact();
      setState(() => _error = result.error ?? tx.otpWrong);
      ref.read(onboardingProvider.notifier).clearOtp();
      _controller.clear();
      _focusNode.requestFocus();
      return;
    }

    await ref.read(sessionProvider.notifier).signIn();
    if (!mounted) return;
    final needsProfile = ref.read(sessionProvider)?.needsProfile ?? false;
    context.go(needsProfile ? Routes.profileSetup : Routes.home);
  }

  /// Keeps the boxes in step. The student taps "Verify" themselves, and the
  /// keyboard closes once all six digits are in so the button is in view.
  void _onCode(String phone, String value) {
    if (_error != null) setState(() => _error = null);
    ref.read(onboardingProvider.notifier).setOtp(value);
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 6) FocusManager.instance.primaryFocus?.unfocus();
  }

  String get _countdownLabel {
    final m = _secondsLeft ~/ 60;
    final s = (_secondsLeft % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final onboarding = ref.watch(onboardingProvider);
    final phone = onboarding.phone.isEmpty
        ? '98765 43210'
        : _formatted(onboarding.phone);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SquareIconButton(
                icon: LucideIcons.arrowLeft,
                onPressed: () => context.pop(),
              ),
              const SizedBox(height: 28),
              Text(tx.otpTitle, style: AppText.h2),
              const SizedBox(height: 6),
              Text.rich(
                TextSpan(
                  style: AppText.bodyLg,
                  children: [
                    TextSpan(text: tx.otpSentTo(phone)),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.baseline,
                      baseline: TextBaseline.alphabetic,
                      child: GestureDetector(
                        onTap: () => context.pop(),
                        child: Text(
                          tx.changeNumber,
                          style: AppText.tabular(
                            15,
                            FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              GestureDetector(
                onTap: () => _focusNode.requestFocus(),
                behavior: HitTestBehavior.opaque,
                child: Stack(
                  children: [
                    // Off-screen field that owns the keyboard and autofill.
                    Opacity(
                      opacity: 0,
                      child: SizedBox(
                        height: 58,
                        child: TextField(
                          controller: _controller,
                          focusNode: _focusNode,
                          autofocus: true,
                          keyboardType: TextInputType.number,
                          autofillHints: const [AutofillHints.oneTimeCode],
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          onChanged: (v) => _onCode(onboarding.phone, v),
                          showCursor: false,
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < 6; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(
                            child: _OtpCell(
                              otp: onboarding.otp,
                              index: i,
                              error: _error != null,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.error_outline,
                        size: 18,
                        color: AppColors.liveInk,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _error!,
                        style: AppText.meta.copyWith(
                          color: AppColors.liveInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              if (_secondsLeft > 0)
                Text.rich(
                  TextSpan(
                    style: AppText.tabular(
                      14,
                      FontWeight.w400,
                      color: AppColors.textMuted,
                    ),
                    children: [
                      TextSpan(text: tx.otpResendIn),
                      TextSpan(
                        text: _countdownLabel,
                        style: AppText.tabular(14, FontWeight.w600),
                      ),
                    ],
                  ),
                )
              else
                GestureDetector(
                  onTap: () => _resend(onboarding.phone),
                  child: Text.rich(
                    TextSpan(
                      style: AppText.tabular(
                        14,
                        FontWeight.w400,
                        color: AppColors.textMuted,
                      ),
                      children: [
                        TextSpan(text: tx.otpDidntGet),
                        TextSpan(
                          text: tx.otpResend,
                          style: AppText.tabular(
                            14,
                            FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 6),
              Text(tx.otpResendLimit, style: AppText.metaSm),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 28),
                child: PrimaryButton(
                  label: _verifying ? tx.verifying : tx.verifyContinue,
                  enabled: onboarding.otpComplete && !_verifying,
                  onPressed: () => _verify(onboarding.phone, onboarding.otp),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatted(String digits) => digits.length > 5
      ? '${digits.substring(0, 5)} ${digits.substring(5)}'
      : digits;
}

class _OtpCell extends StatelessWidget {
  const _OtpCell({required this.otp, required this.index, this.error = false});

  final String otp;
  final int index;

  /// Red boxes after a wrong code, until the student types again.
  final bool error;

  @override
  Widget build(BuildContext context) {
    final digit = index < otp.length ? otp[index] : '';
    final active = index == otp.length;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      height: 58,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? AppColors.primarySoft : AppColors.surface,
        borderRadius: AppRadius.sm,
        border: Border.all(
          color: error
              ? AppColors.liveInk
              : active
              ? AppColors.primary
              : AppColors.borderInput,
          width: error || active ? 1.5 : 1,
        ),
      ),
      child: Text(digit, style: AppText.tabular(24, FontWeight.w600)),
    );
  }
}
