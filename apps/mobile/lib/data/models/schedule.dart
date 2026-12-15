/// Mirrors `public.live_status` for the subset the app renders.
enum SessionKind { live, recorded, test }

/// A row in "Today's schedule" (home) and the calendar day agenda.
class ScheduleItem {
  const ScheduleItem({
    required this.timeLabel,
    required this.title,
    required this.subtitle,
    required this.kind,
    required this.subject,
    this.isNow = false,
    this.joinable = false,
    this.lessonId,
  });

  /// "6:00 PM"
  final String timeLabel;
  final String title;

  /// "Quadratic Equations • Amit Sir"
  final String subtitle;
  final SessionKind kind;
  final String subject;

  /// Highlights the time label — the class happening next.
  final bool isNow;
  final bool joinable;

  /// The lesson "Join now" opens; null for the offline sample agenda, which
  /// opens the sample classroom instead.
  final String? lessonId;
}

/// Mirrors `public.live_status`, narrowed to what the Live screen groups by.
enum LiveStatus { liveNow, upcoming, ended }

/// Mirrors `public.live_sessions`.
class LiveSession {
  const LiveSession({
    required this.id,
    required this.subject,
    required this.title,
    required this.teacherName,
    required this.teacherInitials,
    required this.scheduleLabel,
    required this.studentsEnrolled,
    required this.startsInSeconds,
    this.status = LiveStatus.upcoming,
    this.chapterLabel,
    this.durationLabel,
    this.startsAt,
    this.endsAt,
    this.lessonId,
    this.timed = false,
  });

  final String id;
  final String subject;
  final String title;
  final String teacherName;
  final String teacherInitials;

  /// "Today • 6:00 PM"
  final String scheduleLabel;
  final int studentsEnrolled;
  final int startsInSeconds;
  final LiveStatus status;

  /// "Chapter 04 · Quadratic Equations"
  final String? chapterLabel;

  /// Set once the class has ended and a recording exists.
  final String? durationLabel;

  /// Real start and end times; null for the offline samples.
  final DateTime? startsAt;
  final DateTime? endsAt;

  /// `recording_lesson_id`: the lesson that joining (or watching it back)
  /// opens. Null for the offline samples, which use the sample classroom.
  final String? lessonId;

  /// True when [status] comes from the clock rather than from staff, so it
  /// is worked out again as time passes (see [at]).
  final bool timed;

  /// This session with its status as of [now].
  LiveSession at(DateTime now) {
    if (!timed || startsAt == null) return this;
    final next = statusAt(startsAt!, endsAt, now);
    if (next == status) return this;
    return LiveSession(
      id: id,
      subject: subject,
      title: title,
      teacherName: teacherName,
      teacherInitials: teacherInitials,
      scheduleLabel: scheduleLabel,
      studentsEnrolled: studentsEnrolled,
      startsInSeconds: startsAt!.difference(now).inSeconds,
      status: next,
      chapterLabel: chapterLabel,
      durationLabel: durationLabel,
      startsAt: startsAt,
      endsAt: endsAt,
      lessonId: lessonId,
      timed: timed,
    );
  }

  bool get hasRecording =>
      status == LiveStatus.ended && (durationLabel != null || lessonId != null);

  /// Join opens this long before the start.
  static const joinEarly = Duration(minutes: 10);

  /// Where a class is relative to [now]: live from [joinEarly] before the
  /// start until the end (an hour when no end is set), then ended.
  static LiveStatus statusAt(DateTime starts, DateTime? ends, DateTime now) {
    final end = ends ?? starts.add(const Duration(hours: 1));
    if (now.isAfter(end)) return LiveStatus.ended;
    if (!now.isBefore(starts.subtract(joinEarly))) return LiveStatus.liveNow;
    return LiveStatus.upcoming;
  }
}

/// A day cell in the month grid, with its event dot.
class CalendarDay {
  const CalendarDay({required this.day, this.markColor});

  final int day;

  /// Event-type dot under the date, null when nothing is scheduled.
  final int? markColor;
}

/// A chat/question/note entry inside the live classroom panel.
class LiveMessage {
  const LiveMessage({
    required this.author,
    required this.initials,
    required this.body,
    this.isTeacher = false,
    this.meta,
  });

  final String author;
  final String initials;
  final String body;
  final bool isTeacher;

  /// "Asked by Priya • 12 upvotes" / "Answered"
  final String? meta;
}
