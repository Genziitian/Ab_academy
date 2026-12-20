import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../data/models/content.dart';
import '../../data/models/course.dart';
import '../../data/providers/app_providers.dart';
import '../../data/providers/feature_providers.dart';
import '../../data/providers/remote_providers.dart';
import '../../router/app_router.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/format.dart';
import '../../widgets/batch_card.dart';
import '../../widgets/brand_art.dart';
import '../../widgets/common.dart';
import '../../widgets/course_slider.dart';
import '../../widgets/language_toggle.dart';
import '../../widgets/ui_kit.dart';
import '../../l10n/strings.dart';

/// 06 · Home — greeting, the student's course (or a nudge to explore),
/// the banner slider, quick actions, then every paid course top to bottom.
/// The free demo course is not shown here.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final student = ref.watch(studentProvider);
    final unread = ref.watch(unreadCountProvider);
    // Supabase realtime on `notifications` (a timer on sample data).
    ref.watch(realtimeNotificationProvider);
    final firstName = student.fullName.split(' ').first;
    final freeIds = _freeCourseIds(ref);
    final hasAdminSlides = (ref.watch(bannersProvider).value ?? const [])
        .any((b) => !freeIds.contains(b.courseId));

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(bannersProvider);
            ref.invalidate(liveScheduleProvider);
            ref.invalidate(remoteCatalogProvider(null));
            ref.invalidate(remoteMyCoursesProvider);
            await ref.read(notificationsProvider.notifier).refresh();
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: () => context.go(Routes.more),
                    child: GradientAvatar(initials: firstName, size: 44),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _greeting(),
                          style: AppText.tabular(
                            13,
                            FontWeight.w400,
                            color: AppColors.textMuted,
                          ),
                        ),
                        Text(
                          firstName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.serif(28, height: 1.1),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const LanguageToggle(),
                  const SizedBox(width: 8),
                  _RoundIconButton(
                    icon: LucideIcons.bell,
                    badge: unread,
                    onTap: () => context.push(Routes.notifications),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const _ContinueCard(),
              // Admin-managed slider (App slider in the console) when it has
              // slides; the app's own feature banners otherwise.
              if (hasAdminSlides)
                CourseSlider(
                  padding: const EdgeInsets.only(bottom: 26),
                  hideCourseIds: freeIds,
                )
              else ...[
                const PromoCarousel(),
                const SizedBox(height: 26),
              ],
              const _QuickActions(),
              const SizedBox(height: 30),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Text(tx.coursesForYou, style: AppText.serif(26)),
                  ),
                  GestureDetector(
                    onTap: () => context.go(Routes.store),
                    child: Text(
                      tx.seeAll,
                      style: AppText.tabular(14, FontWeight.w500, color: AppColors.ink)
                          .copyWith(decoration: TextDecoration.underline, decorationColor: AppColors.ruleStrong),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const _HomeCourses(),
            ],
          ),
        ),
      ),
    );
  }

  static Set<String> _freeCourseIds(WidgetRef ref) {
    final catalog = ref.watch(remoteCatalogProvider(null)).value ?? const <Course>[];
    final mine = ref.watch(remoteMyCoursesProvider).value ?? const <Course>[];
    return {
      for (final c in [...catalog, ...mine])
        if (c.priceInr == 0) c.id,
    };
  }

  static String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return tx.goodMorning;
    if (hour < 17) return tx.goodAfternoon;
    return tx.goodEvening;
  }
}

/// The student's most recent course, one tap from where they left off.
class _ContinueCard extends ConsumerWidget {
  const _ContinueCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(remoteMyCoursesProvider);
    if (!async.hasValue) return const SizedBox.shrink();
    // The free demo doesn't count as an enrolment.
    final mine = async.value!.where((c) => c.priceInr > 0).toList();
    if (mine.isEmpty) return const _ExploreCard();
    final course = mine.first;
    final progress = course.progressPercent.clamp(0, 100);
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Material(
        color: AppColors.primaryDeep,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(Routes.courseDetails(course.id)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.continueLearning,
                  style: AppText.eyebrow(color: AppColors.textOnDarkMuted),
                ),
                const SizedBox(height: 8),
                Text(
                  course.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.serif(26, color: AppColors.surface),
                ),
                if (course.nextUpLabel != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    course.nextUpLabel!,
                    style: AppText.tabular(
                      13.5,
                      FontWeight.w500,
                      color: AppColors.textOnDark,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: progress / 100,
                          minHeight: 6,
                          color: AppColors.surface,
                          backgroundColor: AppColors.primaryDeepRaised,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '$progress%',
                      style: AppText.tabular(
                        13,
                        FontWeight.w700,
                        color: AppColors.textOnDark,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        tx.continueLabel,
                        style: AppText.tabular(
                          14,
                          FontWeight.w500,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown instead of "Continue learning" until the student buys a course.
class _ExploreCard extends StatelessWidget {
  const _ExploreCard();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Material(
        color: AppColors.primaryDeep,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.go(Routes.store),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(LucideIcons.graduationCap, color: AppColors.surface, size: 26),
                const SizedBox(height: 12),
                Text(
                  tx.notEnrolledTitle,
                  style: AppText.serif(23, color: AppColors.surface, height: 1.15),
                ),
                const SizedBox(height: 6),
                Text(
                  tx.notEnrolledBody,
                  style: AppText.tabular(14, FontWeight.w400, color: AppColors.textOnDark)
                      .copyWith(height: 1.4),
                ),
                const SizedBox(height: 16),
                Container(
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        tx.exploreCourses,
                        style: AppText.tabular(14.5, FontWeight.w600, color: AppColors.ink),
                      ),
                      const SizedBox(width: 6),
                      const Icon(LucideIcons.arrowRight, size: 16, color: AppColors.ink),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Four shortcuts to what students open most.
class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final items = [
      (LucideIcons.download, tx.downloads, AppColors.accent, Routes.downloads),
      (LucideIcons.fileText, tx.qaFreeNotes, AppColors.teal, Routes.notes),
      (LucideIcons.bookOpen, tx.qaMyCourses, AppColors.violet, Routes.myCourses),
      (LucideIcons.headphones, tx.qaSupport, AppColors.primary, Routes.tickets),
    ];
    return Row(
      children: [
        for (final (icon, label, color, route) in items)
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => context.push(route),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    TintIcon(icon: icon, color: color, size: 52),
                    const SizedBox(height: 8),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: AppText.tabular(12.5, FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: AppColors.surface,
          shape: const CircleBorder(side: BorderSide(color: AppColors.rule)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(icon, size: 20, color: AppColors.ink),
            ),
          ),
        ),
        if (badge > 0)
          Positioned(
            right: -2,
            top: -4,
            child: Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.accent,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Text(
                badge > 9 ? '9+' : '$badge',
                style: AppText.tabular(
                  11,
                  FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// One announcement / notification: tinted bell, title, body, time.
class AnnouncementCard extends ConsumerWidget {
  const AnnouncementCard({super.key, required this.notification});

  final AppNotification notification;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = notification;
    final (icon, color) = switch (n.kind) {
      NotificationKind.live => (LucideIcons.video, AppColors.accent),
      NotificationKind.test => (LucideIcons.clipboardCheck, AppColors.warning),
      NotificationKind.recording => (LucideIcons.playCircle, AppColors.teal),
      NotificationKind.notes => (LucideIcons.fileText, AppColors.success),
      NotificationKind.result => (LucideIcons.award, AppColors.primary),
      NotificationKind.support => (LucideIcons.headphones, AppColors.english),
      NotificationKind.announcement => (LucideIcons.bell, AppColors.violet),
    };
    return SoftCard(
      padding: const EdgeInsets.all(16),
      radius: 20,
      onTap: () {
        ref.read(notificationsProvider.notifier).markRead(n.id);
        final link = n.deepLink;
        if (link != null && link.startsWith('/')) context.push(link);
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TintIcon(icon: icon, color: color, size: 50),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        n.title,
                        style: AppText.tabular(15, FontWeight.w600),
                      ),
                    ),
                    if (n.timeAgo != null) ...[
                      const SizedBox(width: 8),
                      Text(n.timeAgo!, style: AppText.meta),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  n.body,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.tabular(
                    14,
                    FontWeight.w400,
                    color: AppColors.textBody,
                  ).copyWith(height: 1.4),
                ),
              ],
            ),
          ),
          if (n.isUnread) ...[
            const SizedBox(width: 8),
            Container(
              width: 9,
              height: 9,
              margin: const EdgeInsets.only(top: 6),
              decoration: const BoxDecoration(
                color: AppColors.accent,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Courses, top to bottom: the student's own first, then the rest of the
/// catalog.
class _HomeCourses extends ConsumerWidget {
  const _HomeCourses();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(remoteCatalogProvider(null)).value;
    // The free demo course is not shown on Home.
    final catalog = all?.where((c) => c.priceInr > 0).toList();
    final mine = (ref.watch(remoteMyCoursesProvider).value ?? const <Course>[])
        .where((c) => c.priceInr > 0)
        .toList();
    if (catalog == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
      );
    }
    final mineIds = {for (final c in mine) c.id};
    final student = ref.watch(sessionProvider);
    final split = splitForStudent(
      catalog.where((c) => !mineIds.contains(c.id)).toList(),
      student?.categoryIds ?? const [],
    );
    final hasCategories = (student?.categoryIds ?? const []).isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final c in mine) ...[
          BatchCard(course: c, enrolled: true),
          const SizedBox(height: 16),
        ],
        if (hasCategories && split.recommended.isNotEmpty) ...[
          _CourseGroupTitle(tx.recommendedForYou),
        ],
        for (final c in split.recommended) ...[
          BatchCard(course: c, enrolled: false),
          const SizedBox(height: 16),
        ],
        if (hasCategories && split.recommended.isEmpty && mine.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.warningTint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                tx.coursesComingSoonForClass,
                style: AppText.tabular(14, FontWeight.w500,
                    color: AppColors.warningText),
              ),
            ),
          ),
        if (split.others.isNotEmpty) ...[
          _CourseGroupTitle(tx.otherCourses),
          for (final c in split.others) ...[
            BatchCard(course: c, enrolled: false),
            const SizedBox(height: 16),
          ],
        ],
      ],
    );
  }
}

class _CourseGroupTitle extends StatelessWidget {
  const _CourseGroupTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 4, 2, 10),
      child: Text(text, style: AppText.tabular(15, FontWeight.w600)),
    );
  }
}

/// Full-width course card: artwork, then class and language, title,
/// teacher and lectures, and the price or enrolment.
class HomeCourseCard extends StatelessWidget {
  const HomeCourseCard({
    super.key,
    required this.course,
    required this.enrolled,
  });

  final Course course;
  final bool enrolled;

  @override
  Widget build(BuildContext context) {
    final teacher = course.teachers.isEmpty
        ? tx.faculty
        : course.teachers.first.displayName == 'Ajit Sir'
        ? tx.teacherName
        : course.teachers.first.displayName;
    final language =
        course.language.contains('Hindi') && course.language.contains('English')
        ? tx.hindiPlusEnglish
        : tx.language(course.language);
    final free = course.priceInr == 0;

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.rule),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(Routes.courseDetails(course.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: CourseThumbnail(
                url: courseArtwork(course),
                hue: course.thumbnailHue,
                shade: false,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${tx.classNCaps(course.classLevel)}  ·  ${tx.hindi ? language : language.toUpperCase()}',
                    style: AppText.eyebrow(),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    course.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.serif(23, height: 1.12),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    [
                      teacher,
                      if (course.lessonsCount > 0)
                        tx.lecturesPlus(course.lessonsCount),
                    ].join('  ·  '),
                    style: AppText.tabular(
                      13,
                      FontWeight.w500,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1, color: AppColors.divider),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (enrolled)
                        _Badge(
                          label: tx.enrolled,
                          color: AppColors.success,
                          icon: LucideIcons.checkCircle2,
                        )
                      else if (free)
                        _Badge(
                          label: tx.free,
                          color: AppColors.success,
                          icon: LucideIcons.gift,
                        )
                      else ...[
                        Text(
                          formatRupees(course.priceInr),
                          style: AppText.tabular(19, FontWeight.w600),
                        ),
                        if (course.discountPercent > 0) ...[
                          const SizedBox(width: 8),
                          Text(
                            formatRupees(course.originalPriceInr),
                            style: AppText.tabular(
                              13,
                              FontWeight.w500,
                              color: AppColors.textSubtle,
                            ).copyWith(decoration: TextDecoration.lineThrough),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            tx.percentOff(course.discountPercent),
                            style: AppText.tabular(
                              13,
                              FontWeight.w700,
                              color: AppColors.success,
                            ),
                          ),
                        ],
                      ],
                      const Spacer(),
                      Text(
                        enrolled ? tx.continueLabel : tx.view,
                        style: AppText.tabular(
                          14,
                          FontWeight.w500,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        LucideIcons.arrowRight,
                        size: 16,
                        color: AppColors.ink,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color, required this.icon});

  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Text(label, style: AppText.tabular(14, FontWeight.w500, color: color)),
      ],
    );
  }
}
