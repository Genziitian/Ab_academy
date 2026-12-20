import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/models/course.dart';
import '../router/app_router.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../l10n/strings.dart';

/// Course artwork: the uploaded thumbnail when there is one, otherwise the
/// bundled subject art for single-subject Physics / Chemistry / Maths courses
/// and the free demo. Null falls back to the course's gradient.
String? courseArtwork(Course course) {
  final uploaded = course.thumbnailUrl;
  if (uploaded != null && uploaded.isNotEmpty) return uploaded;
  if (course.priceInr == 0) return 'assets/images/art/demo.png';
  if (course.subjects.length != 1) return null;
  return switch (course.subjects.first.toLowerCase()) {
    'physics' => 'assets/images/art/physics.png',
    'chemistry' => 'assets/images/art/chemistry.png',
    'mathematics' || 'maths' || 'math' => 'assets/images/art/maths.png',
    _ => null,
  };
}

class _Promo {
  const _Promo(this.asset, this.label, this.route);
  /// Image asset; null draws the "score 90%" slide in code.
  final String? asset;
  final String label;
  final String route;
}

List<_Promo> get _promos => [
  _Promo(null, tx.promo90Title, Routes.store),
  _Promo(
    'assets/images/promo/batch.png',
    tx.promoBatch,
    Routes.store,
  ),
  _Promo(
    'assets/images/promo/notes.png',
    tx.promoNotes,
    Routes.notes,
  ),
];

/// "Last attempt to score 90%" — the crash course pitch, drawn in code so it
/// follows the app language.
class _Score90Slide extends StatelessWidget {
  const _Score90Slide();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1C1A17), Color(0xFF3A2416)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -18,
            bottom: -34,
            child: Text(
              '90%',
              style: TextStyle(
                fontSize: 120,
                fontWeight: FontWeight.w800,
                height: 1,
                color: AppColors.accent.withValues(alpha: 0.22),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.promo90Eyebrow,
                  style: const TextStyle(
                    fontSize: 10.5,
                    letterSpacing: 1.6,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFF0A97F),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  tx.promo90Title,
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 22,
                    height: 1.1,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: Text(
                    tx.promo90Sub,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.35,
                      color: Color(0xFFE9E2DA),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    tx.exploreCourses,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The app's own feature banners: an auto-advancing, swipeable carousel.
class PromoCarousel extends StatefulWidget {
  const PromoCarousel({super.key});

  @override
  State<PromoCarousel> createState() => _PromoCarouselState();
}

class _PromoCarouselState extends State<PromoCarousel> {
  static const _interval = Duration(seconds: 5);
  final _controller = PageController(viewportFraction: 0.92);
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _restart() {
    _timer?.cancel();
    _timer = Timer.periodic(_interval, (_) {
      if (!_controller.hasClients) return;
      _controller.animateToPage(
        (_page + 1) % _promos.length,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 1260 / 714 / 0.92,
          child: PageView.builder(
            controller: _controller,
            padEnds: false,
            itemCount: _promos.length,
            onPageChanged: (p) {
              setState(() => _page = p);
              _restart();
            },
            itemBuilder: (context, i) {
              final promo = _promos[i];
              return Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Semantics(
                  button: true,
                  label: promo.label,
                  child: GestureDetector(
                    // The store is a tab, so switch to it; the rest open on top.
                    onTap: () => promo.route == Routes.store
                        ? context.go(promo.route)
                        : context.push(promo.route),
                    child: ClipRRect(
                      borderRadius: AppRadius.lg,
                      child: promo.asset == null
                          ? const _Score90Slide()
                          : Image.asset(promo.asset!, fit: BoxFit.cover),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < _promos.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _page ? 22 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: i == _page ? AppColors.accent : AppColors.borderRadio,
                  borderRadius: AppRadius.pill,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
