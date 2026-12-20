/// Facts about the academy shown on About, Contact and the policy pages.
/// Kept in step with `apps/web/src/lib/landing.ts`.
abstract final class Academy {
  static const name = 'Akhand Bharat Academy';
  static const email = 'support@abacademy.in';
  static const site = 'abacademy.in';
  static const address = [
    'Moldiyar Tola, near Gayatri Bhawan',
    'Mokama, Bihar 803302',
  ];

  static const teacher = 'Ajit Sir';
  static const teacherYears = 10;

  static const founders = [
    (
      name: 'Ajit Sir',
      role: 'Founder',
      photo: 'assets/people/ajit-sir.jpg' as String?,
    ),
    (name: 'Sriram', role: 'Co-founder & Developer', photo: null as String?),
  ];

  /// The 35-day plan: classes start, and the course target date (its last day).
  /// Kept in step with BATCH_START / EXAM_DATE in apps/web/src/lib/landing.ts.
  static final batchStart = DateTime(2026, 12, 25);
  static final examDate = DateTime(2027, 1, 28, 9, 30);
  static const planDays = 35;

  /// Lectures promised in every crash course, shown as "20+ lectures".
  static const lecturesPlus = 20;

  /// Live classes are off for now: their screens and links send students home.
  /// Matches LIVE_CLASSES in apps/web/src/lib/landing.ts.
  static const liveClasses = false;

  /// The demo account given to Google Play for app review. It signs in with
  /// email + password and is the only student not asked to verify WhatsApp.
  static const reviewEmail = 'demo@akhandbharatacademy.in';

  /// Date shown on the policy pages; matches LEGAL_UPDATED on the website.
  static const policiesUpdated = '3 November 2026';
}
