import '../../l10n/strings.dart';

/// Mirrors `public.categories`: a class (Class 9–12) or a track such as
/// Bihar Board or Reasoning. Admins add and rename them on the website.
class AppCategory {
  const AppCategory({
    required this.id,
    required this.slug,
    required this.name,
    required this.kind,
    this.nameHi,
    this.classLevel,
  });

  final String id;
  final String slug;
  final String name;
  final String? nameHi;

  /// 'class' or 'track'.
  final String kind;
  final int? classLevel;

  bool get isClass => kind == 'class';

  /// Hindi name when the app is in Hindi and one is set.
  String get label =>
      tx.hindi && (nameHi?.trim().isNotEmpty ?? false) ? nameHi! : name;

  factory AppCategory.fromRow(Map<String, dynamic> row) => AppCategory(
    id: row['id'] as String,
    slug: (row['slug'] as String?) ?? '',
    name: (row['name'] as String?) ?? '',
    nameHi: row['name_hi'] as String?,
    kind: (row['kind'] as String?) ?? 'track',
    classLevel: row['class_level'] as int?,
  );
}
