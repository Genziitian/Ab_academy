import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:lucide_icons/lucide_icons.dart';

import '../../config/academy.dart';
import '../../config/env.dart';
import '../../config/india_states.dart';
import '../../data/mock/mock_data.dart';
import '../../data/models/course.dart';
import '../../data/providers/app_providers.dart';
import '../../data/providers/remote_providers.dart';
import '../../data/remote/payment_service.dart';
import '../../data/remote/repositories.dart';
import '../../router/app_router.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/buttons.dart';
import '../../widgets/brand_art.dart';
import '../../widgets/common.dart';
import '../../widgets/ui_kit.dart';
import 'billdesk_screen.dart';
import '../../l10n/strings.dart';

/// 25 · Checkout — the course, what it includes, the total.
///
/// With Supabase configured, "Pay" sells the course through
/// [PaymentService] (Google Play, or BillDesk when the student picks it). On
/// mock data it completes a test enrolment and the success screen says
/// nothing was charged.
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key, required this.courseId});

  final String courseId;

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _payments = PaymentService();
  bool _paying = false;

  /// For GST: Google requires the buyer's state on every BillDesk sale.
  String? _state;

  String get courseId => widget.courseId;

  Future<void> _pay(Course course) async {
    if (_paying) return;

    if (!ref.read(hasBackendProvider)) {
      context.go(
        Routes.paymentSuccess,
        extra: PaymentReceipt(
          courseId: course.id,
          orderId: MockData.orderId,
          amountInr: course.priceInr,
          method: 'Google Play',
          testMode: true,
        ),
      );
      return;
    }

    if (Env.billDesk && _state == null) {
      showDemoSnack(context, tx.chooseState);
      return;
    }

    setState(() => _paying = true);
    try {
      final receipt = await _payments.buy(
        courseId: course.id,
        amountInr: course.priceInr,
        state: _state,
        openPaymentPage: (page) => Navigator.of(context).push<String>(
          MaterialPageRoute(builder: (_) => BillDeskScreen(page: page)),
        ),
      );
      // The new enrolment shows up in My courses and the store.
      ref.invalidate(remoteMyCoursesProvider);
      ref.invalidate(remoteCatalogProvider(null));
      if (!mounted) return;
      context.go(Routes.paymentSuccess, extra: receipt);
    } on CheckoutException catch (e) {
      if (mounted) showDemoSnack(context, e.message);
    } catch (_) {
      if (mounted) {
        showDemoSnack(context, tx.paymentNotCompleted);
      }
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final remote = ref.watch(remoteCourseProvider(courseId)).value;
    final Course course = remote ?? ref.watch(courseByIdProvider(courseId));
    final teacher = course.teachers.isEmpty
        ? tx.teacherName
        : course.teachers.first.displayName;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppTopBar(
        title: tx.checkout,
        actions: [
          const Icon(LucideIcons.lock, size: 14, color: AppColors.success),
          const SizedBox(width: 4),
          Text(
            tx.secure,
            style: AppText.tabular(
              13,
              FontWeight.w600,
              color: AppColors.success,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        children: [
          Text(
            tx.completeEnrolment,
            style: AppText.eyebrow(color: AppColors.primary),
          ),
          const SizedBox(height: 14),
          // The course being bought.
          SoftCard(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: AppRadius.md,
                        child: SizedBox(
                          width: 76,
                          height: 76,
                          child: CourseThumbnail(
                            url: courseArtwork(course),
                            hue: course.thumbnailHue,
                            shade: false,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tx.classNCaps(course.classLevel),
                              style: AppText.eyebrow(
                                color: AppColors.primary,
                                size: 10,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(course.title, style: AppText.cardTitleLg),
                            const SizedBox(height: 3),
                            Text(tx.withTeacher(teacher), style: AppText.meta),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.divider),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Column(
                    children: [
                      for (final item in [
                        tx.incRecorded,
                        tx.incLive(teacher),
                        tx.incAppWeb,
                        tx.incAccess,
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.checkCircle2,
                                size: 18,
                                color: AppColors.success,
                              ),
                              const SizedBox(width: 10),
                              Expanded(child: Text(item, style: AppText.body)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          if (Env.billDesk) ...[
            DropdownButtonFormField<String>(
              initialValue: _state,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: tx.yourState,
                border: const OutlineInputBorder(),
              ),
              items: [
                for (final s in indiaStates)
                  DropdownMenuItem(
                    value: s,
                    child: Text(stateLabel(s), overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: _paying ? null : (s) => setState(() => _state = s),
            ),
            const SizedBox(height: 16),
          ],
          _Summary(course: course),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                LucideIcons.shieldCheck,
                size: 16,
                color: AppColors.textSubtle,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tx.paymentFinePrint(Academy.email),
                  style: AppText.meta.copyWith(height: 1.5),
                ),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tx.total, style: AppText.meta),
                  Text(
                    formatRupees(course.priceInr),
                    style: AppText.serif(30, height: 1.0),
                  ),
                ],
              ),
              const SizedBox(width: 18),
              Expanded(
                child: PrimaryButton(
                  label: _paying ? tx.openingPayment : tx.paySecurely,
                  enabled: !_paying,
                  onPressed: () => _pay(course),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) {
    final original = course.originalPriceInr > course.priceInr
        ? course.originalPriceInr
        : course.priceInr;
    final discount = original - course.priceInr;
    final row = AppText.tabular(14, FontWeight.w400, color: AppColors.textBody);

    return SoftCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(tx.coursePrice, style: row),
              Text(formatRupees(original), style: row),
            ],
          ),
          if (discount > 0) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(tx.discount, style: row),
                Text(
                  '− ${formatRupees(discount)}',
                  style: row.copyWith(color: AppColors.success),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.divider),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(tx.total, style: AppText.tabular(16, FontWeight.w600)),
              Text(
                formatRupees(course.priceInr),
                style: AppText.serif(30, height: 1.0),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
