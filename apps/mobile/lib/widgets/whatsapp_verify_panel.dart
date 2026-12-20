import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/remote/repositories.dart';
import '../l10n/strings.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

const _green = Color(0xFF168A45);

/// Adds a verified WhatsApp number to the signed-in account, in place:
/// number + Verify → six code boxes appear right here → verified. If the
/// number already has an account, the server joins it into this one.
class WhatsAppVerifyPanel extends StatefulWidget {
  const WhatsAppVerifyPanel({super.key, required this.onVerified});

  /// Called with true when another account was joined into this one.
  final ValueChanged<bool> onVerified;

  @override
  State<WhatsAppVerifyPanel> createState() => _WhatsAppVerifyPanelState();
}

class _WhatsAppVerifyPanelState extends State<WhatsAppVerifyPanel> {
  static const _resendSeconds = 60;

  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  bool _codeSent = false;
  bool _busy = false;
  String? _error;
  Timer? _timer;
  int _secondsLeft = 0;

  String get _digits {
    var d = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
    return d;
  }

  @override
  void initState() {
    super.initState();
    _phone.addListener(() => setState(() {}));
    Repo.warmLinkCode();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  void _countdown() {
    _timer?.cancel();
    setState(() => _secondsLeft = _resendSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _secondsLeft = (_secondsLeft - 1).clamp(0, 999));
      if (_secondsLeft == 0) t.cancel();
    });
  }

  Future<void> _send() async {
    if (_digits.length != 10 || _busy) {
      if (_digits.length != 10) setState(() => _error = tx.enterTenDigits);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Repo.sendLinkCode(_digits);
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        _code.clear();
      });
      _countdown();
      _codeFocus.requestFocus();
    } on ProfileSaveException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = tx.otpSendFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    final code = _code.text.replaceAll(RegExp(r'\D'), '');
    if (code.length != 6 || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final merged = await Repo.verifyLinkCode(_digits, code);
      HapticFeedback.mediumImpact();
      widget.onVerified(merged);
    } on ProfileSaveException catch (e) {
      if (mounted) {
        HapticFeedback.heavyImpact();
        setState(() => _error = e.message);
        _code.clear();
        _codeFocus.requestFocus();
      }
    } catch (_) {
      if (mounted) setState(() => _error = tx.somethingWentWrong);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: _codeSent ? _codeStep() : _numberStep(),
      ),
    );
  }

  Widget _numberStep() {
    return Column(
      key: const ValueKey('number'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.borderInput),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: AppColors.canvas,
                        borderRadius: BorderRadius.horizontal(
                          left: Radius.circular(11),
                        ),
                        border: Border(
                          right: BorderSide(color: AppColors.borderInput),
                        ),
                      ),
                      child: Text(
                        '+91',
                        style: AppText.tabular(
                          16,
                          FontWeight.w400,
                          color: AppColors.textBody,
                        ),
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        maxLength: 11,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')),
                        ],
                        onSubmitted: (_) => _send(),
                        style: AppText.tabular(16, FontWeight.w400),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          counterText: '',
                          isCollapsed: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                          ),
                          hintText: '98765 43210',
                          hintStyle: AppText.tabular(
                            16,
                            FontWeight.w400,
                            color: AppColors.textFaint,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            _GreenButton(
              label: tx.verify,
              busy: _busy,
              enabled: _digits.length == 10,
              onPressed: _send,
            ),
          ],
        ),
        if (_error != null) _errorText(),
      ],
    );
  }

  Widget _codeStep() {
    final code = _code.text;
    return Column(
      key: const ValueKey('code'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text.rich(
          TextSpan(
            style: AppText.meta,
            children: [
              TextSpan(text: tx.otpSentTo(_digits)),
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: GestureDetector(
                  onTap: () => setState(() {
                    _codeSent = false;
                    _error = null;
                    _timer?.cancel();
                  }),
                  child: Text(
                    tx.changeNumber,
                    style: AppText.meta.copyWith(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () => _codeFocus.requestFocus(),
          behavior: HitTestBehavior.opaque,
          child: Stack(
            children: [
              Opacity(
                opacity: 0,
                child: SizedBox(
                  height: 54,
                  child: TextField(
                    controller: _code,
                    focusNode: _codeFocus,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    onChanged: (v) {
                      // Typing again clears the "wrong code" error.
                      setState(() => _error = null);
                      // The student taps "Verify" themselves.
                      if (v.length == 6) _codeFocus.unfocus();
                    },
                    showCursor: false,
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < 6; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: i == code.length
                              ? AppColors.primarySoft
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _error != null
                                ? AppColors.liveInk
                                : i < code.length || i == code.length
                                ? AppColors.ink
                                : AppColors.borderInput,
                            width: _error != null || i == code.length ? 1.5 : 1,
                          ),
                        ),
                        child: Text(
                          i < code.length ? code[i] : '',
                          style: AppText.tabular(22, FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        if (_error != null) _errorText(),
        const SizedBox(height: 10),
        Row(
          children: [
            const Spacer(),
            TextButton(
              onPressed: _busy || _secondsLeft > 0 ? null : _send,
              child: Text(
                _secondsLeft > 0
                    ? '${tx.otpResend} (${_secondsLeft}s)'
                    : tx.otpResend,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _GreenButton(
          label: _busy ? tx.verifying : tx.verify,
          busy: _busy,
          enabled: code.length == 6,
          onPressed: _verify,
          expand: true,
        ),
      ],
    );
  }

  Widget _errorText() => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(Icons.error_outline, size: 18, color: AppColors.liveInk),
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
  );
}

class _GreenButton extends StatelessWidget {
  const _GreenButton({
    required this.label,
    required this.onPressed,
    this.enabled = true,
    this.busy = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool enabled;
  final bool busy;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: enabled || busy ? 1 : 0.5,
      child: Material(
        color: _green,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: enabled && !busy ? onPressed : null,
          child: Container(
            height: 52,
            width: expand ? double.infinity : null,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            alignment: Alignment.center,
            child: busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    label,
                    style: AppText.tabular(
                      16,
                      FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
