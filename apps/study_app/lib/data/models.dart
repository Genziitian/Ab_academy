/// A course for sale in this app: a published course with a Play product.
class Course {
  const Course({
    required this.id,
    required this.title,
    required this.description,
    required this.subjects,
    required this.highlights,
    required this.lessonsCount,
    required this.productId,
    required this.owned,
    this.thumbnailUrl,
  });

  final String id;
  final String title;
  final String description;
  final List<String> subjects;
  final List<String> highlights;
  final int lessonsCount;

  /// Google Play product id (`courses.play_product_id`).
  final String productId;
  final bool owned;
  final String? thumbnailUrl;

  factory Course.fromRow(Map<String, dynamic> r, {required bool owned}) => Course(
    id: r['id'] as String,
    title: (r['title'] as String?) ?? '',
    description: (r['description'] as String?) ?? '',
    subjects: ((r['subjects'] as List?) ?? const []).cast<String>(),
    highlights: ((r['highlights'] as List?) ?? const []).cast<String>(),
    lessonsCount: (r['lessons_count'] as int?) ?? 0,
    productId: r['play_product_id'] as String,
    owned: owned,
    thumbnailUrl: r['thumbnail_url'] as String?,
  );
}

class Lesson {
  const Lesson({
    required this.id,
    required this.title,
    required this.isVideo,
    required this.isFreePreview,
    this.minutes,
  });

  final String id;
  final String title;
  final bool isVideo;
  final bool isFreePreview;
  final int? minutes;
}

class Chapter {
  const Chapter({required this.title, required this.lessons});

  final String title;
  final List<Lesson> lessons;
}
