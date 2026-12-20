import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../data/models/course.dart';
import '../../data/providers/app_providers.dart';
import '../../data/providers/remote_providers.dart';
import '../../router/app_router.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/chips.dart';
import '../../widgets/common.dart';
import '../../widgets/batch_card.dart';
import '../../widgets/course_slider.dart';
import '../../widgets/ui_kit.dart';
import 'my_courses_screen.dart';
import '../../l10n/strings.dart';

/// Search box used on Batches and My Batch.
class _SearchField extends StatelessWidget {
  const _SearchField({required this.hint, required this.onChanged});

  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: w),
    );
    return TextField(
      onChanged: onChanged,
      style: AppText.tabular(16, FontWeight.w400),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppText.tabular(
          16,
          FontWeight.w400,
          color: AppColors.textSubtle,
        ),
        prefixIcon: const Icon(LucideIcons.search, color: AppColors.textMuted),
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: border(AppColors.border),
        enabledBorder: border(AppColors.border),
        focusedBorder: border(AppColors.primary, 1.5),
      ),
    );
  }
}

/// Batches tab: every batch for sale, with search and class filters.
class BatchesScreen extends ConsumerStatefulWidget {
  const BatchesScreen({super.key});

  @override
  ConsumerState<BatchesScreen> createState() => _BatchesScreenState();
}

class _BatchesScreenState extends ConsumerState<BatchesScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: PageTitle(title: tx.batches),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
              child: _SearchField(
                hint: tx.searchBatches,
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Expanded(child: _StoreView(query: _query)),
          ],
        ),
      ),
    );
  }
}

/// My Batch tab: the batches the student has bought.
class MyBatchScreen extends StatefulWidget {
  const MyBatchScreen({super.key});

  @override
  State<MyBatchScreen> createState() => _MyBatchScreenState();
}

class _MyBatchScreenState extends State<MyBatchScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: PageTitle(title: tx.myBatch),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
              child: _SearchField(
                hint: tx.searchMyBatch,
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Expanded(
              child: MyCoursesView(
                query: _query,
                onExplore: () => context.go(Routes.store),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _filters = ['All', 'Class 12', 'Class 11', 'Science', 'Commerce', 'Arts'];

/// Filters are stored in English; this is what the chip shows.
String _filterLabel(String f) => switch (f) {
  'All' => tx.all,
  'Class 12' => tx.classN(12),
  'Class 11' => tx.classN(11),
  _ => tx.subject(f),
};

bool _matches(Course c, String filter) => switch (filter) {
  'Class 12' => c.classLevel == 12,
  'Class 11' => c.classLevel == 11,
  'Science' => c.subjects.any(
    (s) => const ['Physics', 'Chemistry', 'Biology'].contains(s),
  ),
  'Commerce' => c.subjects.contains('Accountancy'),
  'Arts' => c.subjects.contains('History'),
  _ => true,
};

/// 23 · The store: admin-managed slider, then every paid batch.
class _StoreView extends ConsumerWidget {
  const _StoreView({this.query = ''});

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(exploreFilterProvider);
    final catalog = ref.watch(remoteCatalogProvider(null));
    final mine = ref.watch(remoteMyCoursesProvider).value ?? const <Course>[];
    final enrolledIds = {for (final c in mine) c.id};

    return RefreshIndicator(
      onRefresh: () {
        ref.invalidate(bannersProvider);
        return ref.refresh(remoteCatalogProvider(null).future);
      },
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const CourseSlider(padding: EdgeInsets.fromLTRB(18, 0, 18, 18)),
          ChipRow(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              for (final f in _filters)
                FilterChipPill(
                  label: _filterLabel(f),
                  selected: filter == f,
                  onTap: () =>
                      ref.read(exploreFilterProvider.notifier).select(f),
                ),
            ],
          ),
          const SizedBox(height: 16),
          ...catalog.when(
            loading: () => const [
              Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
            error: (error, _) => [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: EmptyState(
                  icon: LucideIcons.wifiOff,
                  title: tx.couldNotLoadCourses,
                  body: tx.checkConnection,
                ),
              ),
            ],
            data: (courses) {
              final q = query.trim().toLowerCase();
              final shown =
                  courses
                      .where((c) => c.priceInr > 0)
                      .where((c) => _matches(c, filter))
                      .where(
                        (c) => q.isEmpty || c.title.toLowerCase().contains(q),
                      )
                      .toList()
                    ..sort((a, b) => (b.rating ?? 0).compareTo(a.rating ?? 0));
              if (shown.isEmpty) {
                return [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: EmptyState(
                      icon: LucideIcons.bookOpen,
                      title: tx.comingSoon,
                      body: filter == 'All'
                          ? tx.newCoursesSoon
                          : tx.noFilterCourses(_filterLabel(filter)),
                    ),
                  ),
                ];
              }
              final studentCats =
                  ref.watch(sessionProvider)?.categoryIds ?? const <String>[];
              final split = splitForStudent(shown, studentCats);
              Widget card(Course course) => Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: BatchCard(
                  course: course,
                  enrolled: enrolledIds.contains(course.id),
                ),
              );
              Widget title(String text) => Padding(
                padding: const EdgeInsets.fromLTRB(22, 4, 20, 10),
                child: Text(text, style: AppText.tabular(15, FontWeight.w600)),
              );
              final grouped = studentCats.isNotEmpty && q.isEmpty;
              return [
                if (grouped && split.recommended.isNotEmpty)
                  title(tx.recommendedForYou),
                if (grouped && split.recommended.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: Text(
                      tx.coursesComingSoonForClass,
                      style: AppText.meta,
                    ),
                  ),
                for (final course in split.recommended) card(course),
                if (grouped && split.others.isNotEmpty) title(tx.otherCourses),
                for (final course in split.others) card(course),
              ];
            },
          ),
        ],
      ),
    );
  }
}
