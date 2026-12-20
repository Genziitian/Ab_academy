import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers/app_providers.dart';
import '../../data/remote/auth_repository.dart';
import '../../router/app_router.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../l10n/strings.dart';

const _bg = Color(0xFFF7F3EC);
const _navy = Color(0xFF1C1814);
const _saffron = Color(0xFFE8742A);
const _gold = Color(0xFFC9A15A);
const _muted = Color(0xFF5E554B);

/// The logo stays at least this long, so the opening never just flashes.
const _minShow = Duration(milliseconds: 700);

/// A slow network never keeps a signed-in student on the logo longer than
/// this; Home loads the rest by itself.
const _maxWait = Duration(seconds: 5);

/// 01 · Opening screen: the logo while the app checks for a saved session,
/// then straight to Home (signed in) or Login. No slides, nothing to skip.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  final _opened = DateTime.now();
  Timer? _go;

  @override
  void initState() {
    super.initState();
    _route();
  }

  Future<void> _route() async {
    var target = Routes.login;
    try {
      if (AuthRepo.enabled && AuthRepo.isSignedIn) {
        await ref
            .read(sessionProvider.notifier)
            .signIn()
            .timeout(_maxWait, onTimeout: () {});
        final needsProfile = ref.read(sessionProvider)?.needsProfile ?? false;
        target = needsProfile ? Routes.profileSetup : Routes.home;
      }
    } catch (_) {
      // Whatever goes wrong, never leave the student stuck on the logo.
      if (AuthRepo.enabled && AuthRepo.isSignedIn) target = Routes.home;
    }
    if (!mounted) return;
    final left = _minShow - DateTime.now().difference(_opened);
    _go = Timer(left.isNegative ? Duration.zero : left, () {
      if (mounted) context.go(target);
    });
  }

  @override
  void dispose() {
    _go?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: _bg,
        body: Stack(
          children: [
            // Soft decorative circle in the corner.
            Positioned(
              right: -90,
              bottom: -60,
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  color: const Color(0xFFECE4D6).withValues(alpha: 0.8),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SafeArea(
              child: Column(
                children: [
                  Expanded(child: _LogoSlide()),
                  Padding(
                    padding: EdgeInsets.only(bottom: 40, top: 12),
                    child: _LoadingDots(),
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

class _LogoSlide extends StatelessWidget {
  const _LogoSlide();

  @override
  Widget build(BuildContext context) {
    final tagline = AppText.tabular(
      14,
      FontWeight.w500,
      color: _muted,
    ).copyWith(letterSpacing: 3.2);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: _navy.withValues(alpha: 0.22),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ClipOval(
                child: Image.asset('assets/images/logo.png', fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 28),
            Text.rich(
              const TextSpan(
                text: 'Akhand Bharat ',
                style: TextStyle(color: _navy),
                children: [
                  TextSpan(
                    text: 'Academy',
                    style: TextStyle(color: _saffron),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
              style: AppText.tabular(
                26,
                FontWeight.w600,
              ).copyWith(letterSpacing: -0.4),
            ),
            const SizedBox(height: 18),
            Container(width: 52, height: 3, color: _gold),
            const SizedBox(height: 18),
            Text(tx.tagline, textAlign: TextAlign.center, style: tagline),
            const SizedBox(height: 6),
            Text(tx.taglineSub, textAlign: TextAlign.center, style: tagline),
          ],
        ),
      ),
    );
  }
}

/// Three dots with the active one sliding along while the app starts.
class _LoadingDots extends StatefulWidget {
  const _LoadingDots();

  @override
  State<_LoadingDots> createState() => _LoadingDotsState();
}

class _LoadingDotsState extends State<_LoadingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final active = (_c.value * 3).floor() % 3;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: i == active ? 18 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: i == active
                      ? AppColors.primary
                      : const Color(0xFFD9CFBF),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ],
        );
      },
    );
  }
}
