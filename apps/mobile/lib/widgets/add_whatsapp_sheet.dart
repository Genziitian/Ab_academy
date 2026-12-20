import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../data/remote/repositories.dart';
import '../l10n/strings.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'buttons.dart';

/// Bottom sheet that adds a verified WhatsApp number to the signed-in
/// account: number → code on WhatsApp → done. If the number already has an
/// account, the server joins it into this one.
///
/// Returns null when closed, false when added, true when an account was joined.
Future<bool?> showAddWhatsAppSheet(BuildContext context) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _AddWhatsAppSheet(),
  );
}

class _AddWhatsAppSheet extends StatefulWidget {
  const _AddWhatsAppSheet();

  @override
  State<_AddWhatsAppSheet> createState() => _AddWhatsAppSheetState();
}

class _AddWhatsAppSheetState extends State<_AddWhatsAppSheet> {
  static const _resendSeconds = 60;

  final _phone = TextEditingController();
  final _code = TextEditingController();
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
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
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
    if (_digits.length != 10) {
      setState(() => _error = tx.enterTenDigits);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Repo.sendLinkCode(_digits);
      if (!mounted) return;
      setState(() => _codeSent = true);
      _countdown();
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
      if (mounted) Navigator.of(context).pop(merged);
    } on ProfileSaveException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = tx.somethingWentWrong);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final digits = (data?.text ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.length < 6) return;
    _code.text = digits.substring(0, 6);
    await _verify();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.messageCircle,
                size: 20,
                color: Color(0xFF1FA855),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _codeSent ? tx.otpTitle : tx.addWhatsApp,
                  style: AppText.h2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _codeSent ? tx.otpSentTo(_digits) : tx.addWhatsAppLead,
            style: AppText.meta,
          ),
          const SizedBox(height: 18),
          if (!_codeSent)
            TextField(
              controller: _phone,
              autofocus: true,
              keyboardType: TextInputType.phone,
              maxLength: 14,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
              ],
              onSubmitted: (_) => _send(),
              decoration: InputDecoration(
                labelText: tx.whatsappNumber,
                prefixText: '+91 ',
                counterText: '',
              ),
            )
          else ...[
            TextField(
              controller: _code,
              autofocus: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              onChanged: (v) {
                if (v.length == 6) _verify();
              },
              style: AppText.tabular(22, FontWeight.w600),
              decoration: InputDecoration(
                labelText: tx.enterCode,
                suffixIcon: IconButton(
                  tooltip: tx.pasteCode,
                  icon: const Icon(LucideIcons.clipboard, size: 18),
                  onPressed: _busy ? null : _paste,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _codeSent = false;
                          _code.clear();
                          _error = null;
                        }),
                  child: Text(tx.changeNumber),
                ),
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
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: AppText.meta.copyWith(color: AppColors.liveInk),
            ),
          ],
          const SizedBox(height: 16),
          PrimaryButton(
            label: _busy
                ? tx.pleaseWait
                : (_codeSent ? tx.verify : tx.sendOtp),
            enabled: !_busy,
            onPressed: _codeSent ? _verify : _send,
          ),
        ],
      ),
    );
  }
}
