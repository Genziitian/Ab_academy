import 'dart:async';

import 'package:flutter/material.dart';

import '../data/api.dart';
import '../data/billing.dart';
import '../data/models.dart';
import '../theme.dart';
import 'player_screen.dart';

class CourseScreen extends StatefulWidget {
  const CourseScreen({super.key, required this.courseId});

  final String courseId;

  @override
  State<CourseScreen> createState() => _CourseScreenState();
}

class _CourseScreenState extends State<CourseScreen> {
  Course? _course;
  List<Chapter> _chapters = const [];
  bool _loading = true;
  bool _failed = false;
  StreamSubscription<({String productId, String? error})>? _purchases;

  @override
  void initState() {
    super.initState();
    Billing.instance.addListener(_rebuild);
    _purchases = Billing.instance.events.listen((e) {
      if (!mounted || e.productId != _course?.productId) return;
      if (e.error == null) {
        snack(context, 'Course unlocked. Enjoy learning!');
        _load();
      } else {
        snack(context, e.error!);
      }
    });
    _load();
  }

  @override
  void dispose() {
    Billing.instance.removeListener(_rebuild);
    _purchases?.cancel();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final course = await Api.course(widget.courseId);
      final chapters = await Api.curriculum(widget.courseId);
      if (course != null) await Billing.instance.load({course.productId});
      if (!mounted) return;
      setState(() {
        _course = course;
        _chapters = chapters;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  void _openLesson(Lesson lesson) {
    final course = _course!;
    if (!lesson.isVideo) {
      snack(context, 'This lesson is not a video.');
      return;
    }
    if (!course.owned && !lesson.isFreePreview) {
      snack(context, 'Buy the course to watch this lesson.');
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerScreen(lessonId: lesson.id, title: lesson.title),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final course = _course;
    return Scaffold(
      appBar: AppBar(),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : course == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _failed ? 'Could not load this course.' : 'This course is no longer available.',
                      textAlign: TextAlign.center,
                    ),
                    if (_failed) TextButton(onPressed: _load, child: const Text('Try again')),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                children: [
                  if (course.subjects.isNotEmpty)
                    Text(
                      course.subjects.join(' · ').toUpperCase(),
                      style: const TextStyle(
                        fontSize: 12,
                        letterSpacing: .6,
                        fontWeight: FontWeight.w600,
                        color: C.accent,
                      ),
                    ),
                  const SizedBox(height: 6),
                  Text(
                    course.title,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: C.ink),
                  ),
                  const SizedBox(height: 8),
                  Text(course.description, style: const TextStyle(fontSize: 15, height: 1.5, color: C.ink2)),
                  const SizedBox(height: 16),
                  _BuyPanel(course: course),
                  if (course.highlights.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    const Text(
                      "What's included",
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    for (final h in course.highlights)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.check, size: 18, color: C.success),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(h, style: const TextStyle(color: C.ink2)),
                            ),
                          ],
                        ),
                      ),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    course.owned ? 'Lessons' : 'Free preview lessons',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  if (_chapters.isEmpty)
                    Text(
                      course.owned ? 'Lessons will appear here soon.' : 'No free previews for this course.',
                      style: const TextStyle(color: C.ink3),
                    ),
                  for (final ch in _chapters) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 6),
                      child: Text(
                        ch.title,
                        style: const TextStyle(fontWeight: FontWeight.w600, color: C.ink2),
                      ),
                    ),
                    Panel(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          for (final (i, l) in ch.lessons.indexed) ...[
                            if (i > 0) const Divider(height: 1, color: C.rule),
                            ListTile(
                              onTap: () => _openLesson(l),
                              leading: Icon(
                                !l.isVideo
                                    ? Icons.description_outlined
                                    : course.owned || l.isFreePreview
                                    ? Icons.play_circle_outline
                                    : Icons.lock_outline,
                                color: C.ink,
                              ),
                              title: Text(l.title, style: const TextStyle(fontSize: 14.5)),
                              subtitle: Text(
                                [
                                  if (l.minutes != null) '${l.minutes} min',
                                  if (!course.owned && l.isFreePreview) 'Free preview',
                                ].join(' · '),
                                style: const TextStyle(color: C.ink3, fontSize: 12.5),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (!course.owned && course.lessonsCount > 0) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Buying unlocks all ${course.lessonsCount} lessons.',
                      style: const TextStyle(color: C.ink3),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

class _BuyPanel extends StatelessWidget {
  const _BuyPanel({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) {
    if (course.owned) {
      return Panel(
        child: Row(
          children: const [
            Icon(Icons.verified_outlined, color: C.success),
            SizedBox(width: 10),
            Expanded(
              child: Text('You own this course.', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
    }

    final billing = Billing.instance;
    final product = billing.products[course.productId];
    final state = billing.stateOf(course.productId);

    if (!billing.available || product == null) {
      return const Panel(
        child: Text(
          'Buying is not available right now. Make sure Google Play is installed and you are signed in to it, then try again.',
          style: TextStyle(color: C.ink2, height: 1.4),
        ),
      );
    }

    final busy = state != BuyState.idle;
    final label = switch (state) {
      BuyState.idle => 'Buy for ${product.price}',
      BuyState.buying => 'Opening Google Play…',
      BuyState.pending => 'Payment pending',
      BuyState.verifying => 'Confirming purchase…',
    };

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(product.price, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          const Text(
            'One-time purchase through Google Play. Not a subscription, nothing renews.',
            style: TextStyle(color: C.ink3, fontSize: 13),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    final error = await billing.buy(course.productId);
                    if (error != null && context.mounted) snack(context, error);
                  },
            child: Text(label),
          ),
          if (state == BuyState.pending) ...[
            const SizedBox(height: 8),
            const Text(
              'Your payment is waiting to be completed. The course unlocks automatically once Google Play confirms it.',
              style: TextStyle(color: C.ink2, fontSize: 13, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}
