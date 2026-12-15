import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart';

SupabaseClient get db => Supabase.instance.client;

/// Thrown when the signed-in student may not play a lesson.
class NoAccess implements Exception {
  const NoAccess();
}

abstract final class Api {
  static String? get userId => db.auth.currentUser?.id;

  /// The id Play stores with each purchase (`obfuscatedAccountId`): a hash
  /// of the account id, so Google never holds anything that identifies the
  /// student, and the server can check a purchase belongs to the caller.
  static String accountHash(String userId) => sha256.convert(utf8.encode(userId)).toString();

  static Future<Set<String>> ownedCourseIds() async {
    final me = userId;
    if (me == null) return {};
    final rows = await db
        .from('enrollments')
        .select('course_id, expires_at')
        .eq('student_id', me)
        .eq('status', 'active');
    final now = DateTime.now();
    return {
      for (final r in rows)
        if (r['expires_at'] == null || DateTime.parse(r['expires_at'] as String).isAfter(now))
          r['course_id'] as String,
    };
  }

  static const _courseFields =
      'id, title, description, subjects, highlights, lessons_count, '
      'thumbnail_url, play_product_id';

  /// Published courses that are on sale in this app (have a Play product).
  static Future<List<Course>> courses() async {
    final rows = await db
        .from('courses')
        .select(_courseFields)
        .eq('is_published', true)
        .not('play_product_id', 'is', null)
        .order('title');
    final owned = await ownedCourseIds();
    return [for (final r in rows) Course.fromRow(r, owned: owned.contains(r['id']))];
  }

  static Future<Course?> course(String id) async {
    final row = await db.from('courses').select(_courseFields).eq('id', id).maybeSingle();
    if (row == null || row['play_product_id'] == null) return null;
    final owned = await ownedCourseIds();
    return Course.fromRow(row, owned: owned.contains(id));
  }

  /// The lessons the student can see, by chapter: every lesson once the
  /// course is owned, only the free previews before (row-level security
  /// decides, not the app).
  static Future<List<Chapter>> curriculum(String courseId) async {
    final rows = await db
        .from('lessons')
        .select('''
          id, title, lesson_type, sort_order, duration_seconds, is_demo,
          chapters!inner (
            id, title, sort_order,
            subjects!inner ( sort_order, course_batches!inner ( course_id ) )
          )
        ''')
        .eq('is_published', true)
        .eq('chapters.subjects.course_batches.course_id', courseId)
        .order('sort_order');

    final byChapter = <String, ({String title, int order, List<Lesson> lessons})>{};
    for (final r in rows) {
      final ch = r['chapters'] as Map<String, dynamic>;
      final subjectOrder = (ch['subjects'] as Map<String, dynamic>)['sort_order'] as int? ?? 0;
      final entry = byChapter.putIfAbsent(
        ch['id'] as String,
        () => (
          title: ch['title'] as String,
          order: subjectOrder * 1000 + ((ch['sort_order'] as int?) ?? 0),
          lessons: <Lesson>[],
        ),
      );
      final seconds = r['duration_seconds'] as int?;
      entry.lessons.add(
        Lesson(
          id: r['id'] as String,
          title: r['title'] as String,
          isVideo: r['lesson_type'] == 'VIDEO',
          isFreePreview: (r['is_demo'] as bool?) ?? false,
          minutes: seconds == null ? null : (seconds / 60).round(),
        ),
      );
    }
    final chapters = byChapter.values.toList()..sort((a, b) => a.order.compareTo(b.order));
    return [for (final c in chapters) Chapter(title: c.title, lessons: c.lessons)];
  }

  /// The YouTube id of a lesson, asked for only when it is about to play.
  /// The server returns it only for free previews or an owned course.
  static Future<String?> lessonVideo(String lessonId) async {
    try {
      final rows = await db.rpc('lesson_playback', params: {'p_lesson_id': lessonId});
      final list = (rows as List).cast<Map<String, dynamic>>();
      if (list.isEmpty || list.first['provider'] != 'youtube') return null;
      return list.first['video_ref'] as String?;
    } on PostgrestException catch (e) {
      if (e.code == '42501') throw const NoAccess();
      rethrow;
    }
  }

  /// Asks for the account and its data to be deleted. Staff carry it out
  /// within three days; signing in again before then does not undo it.
  static Future<void> requestAccountDeletion(String? reason) async {
    await db.rpc('request_deletion', params: {'p_kind': 'account', 'p_reason': reason});
  }

  /// Sends a Play purchase to the server, which checks it with Google and
  /// unlocks the course. Returns null on success, otherwise the reason.
  static Future<String?> verifyPurchase({required String productId, required String purchaseToken}) async {
    try {
      final res = await db.functions.invoke(
        'play-billing',
        body: {'action': 'verify', 'product_id': productId, 'purchase_token': purchaseToken},
      );
      final data = res.data;
      if (data is Map && data['ok'] == true) return null;
      return (data is Map ? data['error'] as String? : null) ?? 'Could not confirm the purchase.';
    } on FunctionException catch (e) {
      final details = e.details;
      return (details is Map ? details['error'] as String? : null) ?? 'Could not confirm the purchase.';
    } catch (_) {
      return 'No connection. Your purchase is safe; it will be confirmed when you are back online.';
    }
  }
}
