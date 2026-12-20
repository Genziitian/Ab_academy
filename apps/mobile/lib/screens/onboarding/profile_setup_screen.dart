import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../data/models/category.dart';
import '../../data/providers/app_providers.dart';
import '../../data/providers/remote_providers.dart';
import '../../data/remote/repositories.dart';
import '../../data/remote/supabase_client.dart';
import '../../l10n/strings.dart';
import '../../router/app_router.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/whatsapp_verify_panel.dart';
import '../../widgets/buttons.dart';
import '../../widgets/common.dart';

/// "Complete your profile": name, email or WhatsApp number, class and the
/// tracks the student is also preparing for. Shown once after the first
/// sign-in (until a name and class are saved) and opened from Profile to edit.
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key, this.editing = false});

  final bool editing;

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  String? _classId;
  final Set<String> _tracks = {};
  bool _seeded = false;
  bool _saving = false;
  String? _error;

  /// The account's own sign-in email (Google or email + password).
  String? get _signInEmail {
    final e = Api.currentUser?.email?.trim();
    return e == null || e.isEmpty ? null : e;
  }

  /// Class number (9–12) of the chosen class, for the instant update.
  int? get _classLevel {
    final all = ref.read(categoriesProvider).value ?? const <AppCategory>[];
    for (final c in all) {
      if (c.id == _classId) return c.classLevel;
    }
    return null;
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  /// Fills the form once from the saved profile.
  void _seed(List<AppCategory> categories) {
    if (_seeded) return;
    _seeded = true;
    final student = ref.read(sessionProvider);
    if (student == null) return;
    if (student.fullName != 'Student') _name.text = student.fullName;
    _email.text = student.email ?? '';
    final byId = {for (final c in categories) c.id: c};
    for (final id in student.categoryIds) {
      final c = byId[id];
      if (c == null) continue;
      if (c.isClass) {
        _classId = c.id;
      } else {
        _tracks.add(c.id);
      }
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final email = _email.text.trim();
    if (name.isEmpty) return setState(() => _error = tx.enterYourName);
    if (_classId == null) return setState(() => _error = tx.chooseYourClass);
    if (ref.read(sessionProvider)?.whatsappRequired ?? false) {
      return setState(() => _error = tx.verifyWhatsAppFirst);
    }
    if (_signInEmail == null &&
        email.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return setState(() => _error = tx.invalidEmail);
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    if (!ref.read(hasBackendProvider)) {
      if (mounted) _leave();
      return;
    }

    try {
      final ok = await Repo.saveProfile(
        fullName: name,
        email: _signInEmail == null ? email : null,
        categoryIds: [_classId!, ..._tracks],
      );
      if (!mounted) return;
      if (!ok) {
        setState(() {
          _saving = false;
          _error = tx.emailTaken;
        });
        return;
      }
      // Show the saved profile straight away; reload from the server in the
      // background instead of making the student wait for it.
      final session = ref.read(sessionProvider.notifier);
      session.applyProfile(
        fullName: name,
        email: _signInEmail == null ? email : null,
        categoryIds: [_classId!, ..._tracks],
        classLevel: _classLevel,
      );
      unawaited(session.refreshFromBackend());
      ref.invalidate(remoteCatalogProvider);
      ref.invalidate(remoteStudentProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tx.profileSaved)));
      _leave();
    } on ProfileSaveException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = tx.somethingWentWrong;
        });
      }
    }
  }

  void _leave() {
    if (widget.editing && context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.home);
    }
  }

  Future<void> _onWhatsAppVerified(bool merged) async {
    await ref.read(sessionProvider.notifier).refreshFromBackend();
    if (mounted && _error == tx.verifyWhatsAppFirst) {
      setState(() => _error = null);
    }
    ref.invalidate(remoteMyCoursesProvider);
    ref.invalidate(remoteCatalogProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(merged ? tx.whatsappMerged : tx.whatsappAdded)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider);
    final student = ref.watch(sessionProvider);
    final phone = student?.verifiedPhone;

    return PopScope(
      canPop: widget.editing,
      child: Scaffold(
        backgroundColor: AppColors.surface,
        appBar: widget.editing ? AppTopBar(title: tx.editProfile) : null,
        body: SafeArea(
          child: categories.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: TextButton(
                onPressed: () => ref.invalidate(categoriesProvider),
                child: Text(tx.tryAgain),
              ),
            ),
            data: (all) {
              _seed(all);
              final classes = all.where((c) => c.isClass).toList();
              final tracks = all.where((c) => !c.isClass).toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                      children: [
                        if (!widget.editing) ...[
                          const _Steps(),
                          const SizedBox(height: 18),
                          Text(tx.profileSetupTitle, style: AppText.h2),
                          const SizedBox(height: 6),
                          Text(tx.profileSetupLead, style: AppText.bodyLg),
                          const SizedBox(height: 22),
                        ],
                        _Section(
                          step: widget.editing ? null : 1,
                          title: tx.aboutYou,
                          children: [
                            Row(
                              children: [
                                ValueListenableBuilder(
                                  valueListenable: _name,
                                  builder: (_, value, _) =>
                                      _Avatar(name: value.text),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: TextField(
                                    controller: _name,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    autofillHints: const [AutofillHints.name],
                                    maxLength: 80,
                                    decoration: InputDecoration(
                                      labelText: tx.yourName,
                                      hintText: tx.yourNameHint,
                                      counterText: '',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            if (_signInEmail != null)
                              _ReadOnlyRow(
                                icon: LucideIcons.mail,
                                label: tx.emailFromSignIn,
                                value: _signInEmail!,
                              )
                            else
                              TextField(
                                controller: _email,
                                keyboardType: TextInputType.emailAddress,
                                autofillHints: const [AutofillHints.email],
                                decoration: InputDecoration(
                                  labelText: tx.emailOptional,
                                  hintText: tx.emailHint,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _Section(
                          step: widget.editing ? null : 2,
                          title: tx.whatsappNumber,
                          hint: phone == null
                              ? (student?.whatsappRequired ?? false)
                                    ? tx.whatsappRequiredHint
                                    : tx.whatsappVerifyHint
                              : null,
                          children: [
                            if (phone != null)
                              _ReadOnlyRow(
                                icon: LucideIcons.messageCircle,
                                label: tx.whatsappNumber,
                                value: phone,
                              )
                            else
                              WhatsAppVerifyPanel(
                                onVerified: _onWhatsAppVerified,
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _Section(
                          step: widget.editing ? null : 3,
                          title: tx.yourClass,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final c in classes)
                                  _Pill(
                                    label: c.label,
                                    selected: _classId == c.id,
                                    onTap: () => setState(() {
                                      _classId = c.id;
                                      _error = null;
                                    }),
                                  ),
                              ],
                            ),
                            if (tracks.isNotEmpty) ...[
                              const SizedBox(height: 18),
                              Text(
                                tx.alsoPreparingFor,
                                style: AppText.tabular(
                                  14,
                                  FontWeight.w600,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final c in tracks)
                                    _Pill(
                                      label: c.label,
                                      multi: true,
                                      selected: _tracks.contains(c.id),
                                      onTap: () => setState(() {
                                        _tracks.contains(c.id)
                                            ? _tracks.remove(c.id)
                                            : _tracks.add(c.id);
                                      }),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.liveTint,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.dangerBorder),
                            ),
                            child: Text(
                              _error!,
                              style: AppText.meta.copyWith(
                                color: AppColors.liveInk,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    child: PrimaryButton(
                      label: _saving
                          ? tx.saving
                          : (widget.editing ? tx.save : tx.saveAndContinue),
                      enabled: !_saving,
                      onPressed: _save,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ReadOnlyRow extends StatelessWidget {
  const _ReadOnlyRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppText.metaSm),
                const SizedBox(height: 2),
                Text(value, style: AppText.tabular(15, FontWeight.w500)),
              ],
            ),
          ),
          const Icon(LucideIcons.check, size: 16, color: AppColors.success),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.children,
    this.step,
    this.hint,
  });

  final int? step;
  final String title;
  final String? hint;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (step != null) ...[
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppColors.ink,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$step',
                    style: AppText.tabular(
                      12,
                      FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Text(title, style: AppText.tabular(16, FontWeight.w600)),
            ],
          ),
          if (hint != null) ...[
            const SizedBox(height: 6),
            Text(hint!, style: AppText.meta),
          ],
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.multi = false,
  });

  final String label;
  final bool selected;
  final bool multi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? (multi ? AppColors.warningTint : AppColors.ink)
        : AppColors.surface;
    final fg = selected
        ? (multi ? AppColors.warningInk : Colors.white)
        : AppColors.ink;
    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected
                  ? (multi ? AppColors.warning : AppColors.ink)
                  : AppColors.borderStrong,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected || multi) ...[
                Icon(
                  selected ? LucideIcons.check : LucideIcons.plus,
                  size: 15,
                  color: fg,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: AppText.tabular(14, FontWeight.w600, color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final letters = parts.isEmpty
        ? 'AB'
        : parts.length == 1
        ? parts.first.substring(0, parts.first.length.clamp(0, 2))
        : '${parts.first[0]}${parts.last[0]}';
    return Container(
      width: 54,
      height: 54,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.warningTint,
        shape: BoxShape.circle,
      ),
      child: Text(
        letters.toUpperCase(),
        style: AppText.tabular(
          18,
          FontWeight.w700,
          color: AppColors.warningInk,
        ),
      ),
    );
  }
}

/// "1 Verify number — 2 Your profile".
class _Steps extends StatelessWidget {
  const _Steps();

  @override
  Widget build(BuildContext context) {
    Widget dot(String n) => Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.ink,
        shape: BoxShape.circle,
      ),
      child: Text(
        n,
        style: AppText.tabular(11, FontWeight.w700, color: Colors.white),
      ),
    );
    return Row(
      children: [
        dot('✓'),
        const SizedBox(width: 6),
        Text(tx.stepSignedIn, style: AppText.metaSm),
        Container(
          width: 28,
          height: 1,
          margin: const EdgeInsets.symmetric(horizontal: 8),
          color: AppColors.borderStrong,
        ),
        dot('2'),
        const SizedBox(width: 6),
        Text(
          tx.stepProfile,
          style: AppText.tabular(12, FontWeight.w600, color: AppColors.ink),
        ),
      ],
    );
  }
}
