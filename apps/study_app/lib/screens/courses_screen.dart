import 'dart:async';

import 'package:flutter/material.dart';

import '../config.dart';
import '../data/api.dart';
import '../data/billing.dart';
import '../data/models.dart';
import '../theme.dart';
import 'account_screen.dart';
import 'course_screen.dart';

class CoursesScreen extends StatefulWidget {
  const CoursesScreen({super.key});

  @override
  State<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends State<CoursesScreen> {
  late Future<List<Course>> _courses = _load();
  StreamSubscription<({String productId, String? error})>? _purchases;

  Future<List<Course>> _load() async {
    final list = await Api.courses();
    await Billing.instance.load({for (final c in list) c.productId});
    return list;
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _courses = next);
    await next;
  }

  @override
  void initState() {
    super.initState();
    // A course bought elsewhere in the app shows as owned here too.
    _purchases = Billing.instance.events.listen((e) {
      if (e.error == null && mounted) _refresh();
    });
  }

  @override
  void dispose() {
    _purchases?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(Config.appName),
        actions: [
          IconButton(
            tooltip: 'Account',
            icon: const Icon(Icons.person_outline),
            onPressed: () =>
                Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountScreen())),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<Course>>(
          future: _courses,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return _Message(
                icon: Icons.wifi_off,
                title: 'Could not load courses',
                body: 'Check your connection and pull down to try again.',
              );
            }
            final courses = snap.data!;
            if (courses.isEmpty) {
              return const _Message(
                icon: Icons.menu_book_outlined,
                title: 'No courses yet',
                body: 'New courses will appear here.',
              );
            }
            final owned = courses.where((c) => c.owned).toList();
            final more = courses.where((c) => !c.owned).toList();
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                if (owned.isNotEmpty) ...[
                  const _Heading('My courses'),
                  for (final c in owned) _CourseCard(course: c, onChanged: _refresh),
                  const SizedBox(height: 12),
                ],
                if (more.isNotEmpty) ...[
                  _Heading(owned.isEmpty ? 'Courses' : 'More courses'),
                  for (final c in more) _CourseCard(course: c, onChanged: _refresh),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 8, 0, 10),
    child: Text(
      text,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.ink2),
    ),
  );
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course, required this.onChanged});

  final Course course;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final price = Billing.instance.products[course.productId]?.price;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => CourseScreen(courseId: course.id)));
          onChanged();
        },
        child: Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (course.subjects.isNotEmpty)
                Text(
                  course.subjects.join(' · ').toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11.5,
                    letterSpacing: .6,
                    fontWeight: FontWeight.w600,
                    color: C.accent,
                  ),
                ),
              const SizedBox(height: 6),
              Text(
                course.title,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: C.ink),
              ),
              const SizedBox(height: 4),
              Text(
                course.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: C.ink2, height: 1.4),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text('${course.lessonsCount} lessons', style: const TextStyle(color: C.ink3, fontSize: 13)),
                  const Spacer(),
                  if (course.owned)
                    const _Tag('Owned', C.success, C.successSoft)
                  else if (price != null)
                    Text(
                      price,
                      style: const TextStyle(fontWeight: FontWeight.w700, color: C.ink),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.fg, this.bg);
  final String text;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
    child: Text(
      text,
      style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(32, 120, 32, 32),
    children: [
      Icon(icon, size: 36, color: C.ink3),
      const SizedBox(height: 12),
      Text(
        title,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 6),
      Text(
        body,
        textAlign: TextAlign.center,
        style: const TextStyle(color: C.ink2),
      ),
    ],
  );
}
