import 'package:flutter/material.dart';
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
import '../../widgets/add_whatsapp_sheet.dart';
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
      await ref.read(sessionProvider.notifier).refreshFromBackend();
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

  Future<void> _addWhatsApp() async {
    final merged = await showAddWhatsAppSheet(context);
    if (merged == null || !mounted) return;
    await ref.read(sessionProvider.notifier).refreshFromBackend();
    ref.invalidate(remoteMyCoursesProvider);
    ref.invalidate(remoteCatalogProvider);
    if (!mounted) return;
    setState(() {});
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
                          Text(tx.profileSetupTitle, style: AppText.h2),
                          const SizedBox(height: 6),
                          Text(tx.profileSetupLead, style: AppText.bodyLg),
                          const SizedBox(height: 24),
                        ],
                        TextField(
                          controller: _name,
                          textCapitalization: TextCapitalization.words,
                          autofillHints: const [AutofillHints.name],
                          maxLength: 80,
                          decoration: InputDecoration(
                            labelText: tx.yourName,
                            hintText: tx.yourNameHint,
                            counterText: '',
                          ),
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
                        const SizedBox(height: 14),
                        if (phone != null)
                          _ReadOnlyRow(
                            icon: LucideIcons.messageCircle,
                            label: tx.whatsappNumber,
                            value: phone,
                          )
                        else
                          OutlinedButton.icon(
                            onPressed: _saving ? null : _addWhatsApp,
                            icon: const Icon(
                              LucideIcons.messageCircle,
                              size: 18,
                              color: Color(0xFF1FA855),
                            ),
                            label: Text(tx.addWhatsApp),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                              foregroundColor: AppColors.ink,
                            ),
                          ),
                        const SizedBox(height: 26),
                        Text(tx.yourClass, style: AppText.cardTitleLg),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final c in classes)
                              ChoiceChip(
                                label: Text(c.label),
                                selected: _classId == c.id,
                                onSelected: (_) => setState(() {
                                  _classId = c.id;
                                  _error = null;
                                }),
                              ),
                          ],
                        ),
                        if (tracks.isNotEmpty) ...[
                          const SizedBox(height: 24),
                          Text(tx.alsoPreparingFor, style: AppText.cardTitleLg),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final c in tracks)
                                FilterChip(
                                  label: Text(c.label),
                                  selected: _tracks.contains(c.id),
                                  onSelected: (on) => setState(() {
                                    on ? _tracks.add(c.id) : _tracks.remove(c.id);
                                  }),
                                ),
                            ],
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 18),
                          Text(
                            _error!,
                            style: AppText.meta.copyWith(
                              color: AppColors.liveInk,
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
