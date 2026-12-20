import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../config/academy.dart';
import '../config/env.dart';
import '../data/models/course.dart';
import '../l10n/strings.dart';
import '../router/app_router.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/format.dart';
import 'brand_art.dart';
import 'common.dart';

/// A batch (course) for sale: big picture (16:9 or 1:1, set in the admin
/// panel), class and language, title, subject, start date, price with the
/// discount, and Buy Now next to an arrow that opens the details.
class BatchCard extends StatelessWidget {
  const BatchCard({super.key, required this.course, this.enrolled = false});

  final Course course;
  final bool enrolled;

  @override
  Widget build(BuildContext context) {
    void openDetails() => context.push(Routes.courseDetails(course.id));
    void buy() => Env.inAppPurchase
        ? context.push(Routes.checkout(course.id))
        : openDetails();
    void openCourse() => context.push(Routes.curriculum, extra: course.id);

    final language = course.language.toLowerCase().contains('hinglish')
        ? 'HINGLISH'
        : course.language.toLowerCase().contains('english') &&
              course.language.toLowerCase().contains('hindi')
        ? 'HINDI + ENGLISH'
        : course.language.toUpperCase();
    final subject = [
      if (course.subjects.isNotEmpty)
        course.subjects.map(tx.subject).join(' · '),
      tx.lecturesPlus(Academy.lecturesPlus),
    ].join('  ·  ');
    final start = Academy.batchStart;
    final started = !DateTime.now().isBefore(start);
    final dateLabel = tx.shortDate(start);

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.rule),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enrolled ? openCourse : openDetails,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: course.thumbnailAspect,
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
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tx.classN(course.classLevel),
                          style: AppText.tabular(
                            15,
                            FontWeight.w600,
                            color: AppColors.accent,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.textMuted),
                        ),
                        child: Text(
                          language,
                          style: AppText.tabular(11.5, FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    course.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.serif(22, height: 1.15),
                  ),
                  ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          LucideIcons.bookOpen,
                          size: 16,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            subject,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.tabular(
                              14,
                              FontWeight.w500,
                              color: AppColors.textBody,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: started ? AppColors.liveInk : AppColors.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        started
                            ? tx.batchOngoing(dateLabel)
                            : tx.batchStarts(dateLabel),
                        style: AppText.tabular(
                          13.5,
                          FontWeight.w500,
                          color: AppColors.textBody,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: enrolled
                            ? Row(
                                children: [
                                  const Icon(
                                    LucideIcons.checkCircle2,
                                    size: 18,
                                    color: AppColors.success,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    tx.enrolled,
                                    style: AppText.tabular(
                                      15,
                                      FontWeight.w600,
                                      color: AppColors.success,
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.baseline,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      Text(
                                        formatRupees(course.priceInr),
                                        style: AppText.tabular(
                                          21,
                                          FontWeight.w700,
                                        ),
                                      ),
                                      if (course.discountPercent > 0) ...[
                                        const SizedBox(width: 6),
                                        Text(
                                          formatRupees(course.originalPriceInr),
                                          style:
                                              AppText.tabular(
                                                13.5,
                                                FontWeight.w400,
                                                color: AppColors.textMuted,
                                              ).copyWith(
                                                decoration:
                                                    TextDecoration.lineThrough,
                                              ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  if (course.discountPercent > 0)
                                    Text(
                                      tx.percentOffCaps(course.discountPercent),
                                      style: AppText.tabular(
                                        14,
                                        FontWeight.w600,
                                        color: AppColors.success,
                                      ),
                                    ),
                                ],
                              ),
                      ),
                      SizedBox(
                        height: 46,
                        child: FilledButton(
                          onPressed: enrolled ? openCourse : buy,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.ink,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 22),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Text(
                            enrolled ? tx.continueLabel : tx.buyNow,
                            style: AppText.tabular(
                              15.5,
                              FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 46,
                        height: 46,
                        child: OutlinedButton(
                          onPressed: openDetails,
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            side: const BorderSide(color: AppColors.ruleStrong),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Icon(
                            LucideIcons.chevronRight,
                            color: AppColors.ink,
                          ),
                        ),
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
