-- Migration 18: demo classes in every course, and a dummy live schedule.
--
-- 1. Physics, Chemistry and Maths each get a free "Demo classes" chapter at
--    the top of the curriculum. It copies the six lessons of the Free Demo
--    Course (four recorded lectures and two notes PDFs), marked is_demo, so
--    anyone signed in can open them. The videos are Maths lectures until the
--    real ones are uploaded; replace them in Admin → Content.
--
-- 2. Dummy live classes every day from 5 to 18 December 2026 (IST), one per
--    course: Physics 4 PM, Chemistry 5 PM, Maths 6 PM, Free Demo Course 7 PM,
--    an hour each. Each class points at one of the demo lectures through
--    recording_lesson_id, which is what "Join now" opens in the app and on
--    the website from ten minutes before the start until the end.
--
-- Ids are derived from fixed inputs and every insert is `on conflict do
-- nothing`, so re-running this file changes nothing. To remove the dummy
-- classes later:
--   delete from public.live_sessions where description like 'Demo class%';

-- ------------------------------------------------------------ demo chapters

with targets(course_id, subject_id) as (
  values
    ('c0000000-0000-4000-8000-000000000002'::uuid, 'ba000000-0000-4000-8000-000000000012'::uuid), -- Physics
    ('c0000000-0000-4000-8000-000000000007'::uuid, 'ba000000-0000-4000-8000-000000000017'::uuid), -- Chemistry
    ('c0000000-0000-4000-8000-000000000008'::uuid, 'ba000000-0000-4000-8000-000000000018'::uuid)  -- Maths
)
insert into public.chapters (id, subject_id, title, sort_order)
select md5('ab-demo-chapter:' || t.course_id)::uuid, t.subject_id, 'Demo classes (free)', 0
from targets t
on conflict (id) do nothing;

-- The Free Demo Course's lessons, copied into each demo chapter.
with targets(course_id) as (
  values
    ('c0000000-0000-4000-8000-000000000002'::uuid),
    ('c0000000-0000-4000-8000-000000000007'::uuid),
    ('c0000000-0000-4000-8000-000000000008'::uuid)
),
source as (
  select l.*, row_number() over (order by ch.sort_order, l.sort_order) as ord
  from public.lessons l
  join public.chapters ch on ch.id = l.chapter_id
  where ch.subject_id = 'ba000000-0000-4000-8000-0000000000f1'
)
insert into public.lessons (
  id, chapter_id, title, lesson_type, sort_order, duration_seconds,
  video_provider, video_ref, is_demo, is_published
)
select md5('ab-demo-lesson:' || t.course_id || ':' || s.id)::uuid,
       md5('ab-demo-chapter:' || t.course_id)::uuid,
       s.title, s.lesson_type, s.ord::int, s.duration_seconds,
       s.video_provider, s.video_ref, true, true
from targets t
cross join source s
on conflict (id) do nothing;

-- Their notes PDFs.
with targets(course_id) as (
  values
    ('c0000000-0000-4000-8000-000000000002'::uuid),
    ('c0000000-0000-4000-8000-000000000007'::uuid),
    ('c0000000-0000-4000-8000-000000000008'::uuid)
)
insert into public.lesson_resources (
  id, lesson_id, title, resource_type, source, drive_file_id, is_downloadable
)
select md5('ab-demo-resource:' || t.course_id || ':' || r.id)::uuid,
       md5('ab-demo-lesson:' || t.course_id || ':' || r.lesson_id)::uuid,
       r.title, r.resource_type, r.source, r.drive_file_id, r.is_downloadable
from targets t
cross join public.lesson_resources r
where r.lesson_id in (
  '1e000000-0000-4000-8000-0000000000f2',
  '1e000000-0000-4000-8000-0000000000f4'
)
on conflict (id) do nothing;

-- Course cards: two lessons per chapter plus the six demo lessons.
update public.courses set lessons_count = 34 where id = 'c0000000-0000-4000-8000-000000000002';
update public.courses set lessons_count = 26 where id = 'c0000000-0000-4000-8000-000000000007';
update public.courses set lessons_count = 32 where id = 'c0000000-0000-4000-8000-000000000008';

-- ------------------------------------------------------------ live schedule

with courses(course_id, batch_id, subject_id, hour, is_free) as (
  values
    ('c0000000-0000-4000-8000-000000000002'::uuid, 'ba000000-0000-4000-8000-000000000002'::uuid,
     'ba000000-0000-4000-8000-000000000012'::uuid, 16, false),
    ('c0000000-0000-4000-8000-000000000007'::uuid, 'ba000000-0000-4000-8000-000000000007'::uuid,
     'ba000000-0000-4000-8000-000000000017'::uuid, 17, false),
    ('c0000000-0000-4000-8000-000000000008'::uuid, 'ba000000-0000-4000-8000-000000000008'::uuid,
     'ba000000-0000-4000-8000-000000000018'::uuid, 18, false),
    ('c0000000-0000-4000-8000-0000000000f0'::uuid, 'ba000000-0000-4000-8000-0000000000f0'::uuid,
     'ba000000-0000-4000-8000-0000000000f1'::uuid, 19, true)
),
-- The four recorded lectures, rotated day by day.
videos(n, lesson_id, topic, video_ref) as (
  values
    (0, '1e000000-0000-4000-8000-0000000000f1'::uuid, 'Sets, Relations & Functions', 'TuK415Wz0Q0'),
    (1, '1e000000-0000-4000-8000-0000000000f3'::uuid, 'Statistics', '2Pf9oKazhiQ'),
    (2, '1e000000-0000-4000-8000-0000000000f5'::uuid, 'Vectors & Matrices', 'W76RnM-86DE'),
    (3, '1e000000-0000-4000-8000-0000000000f6'::uuid, 'Linear Equations & Determinants', 'Nd48fIotQyo')
),
slots as (
  select c.*, d.day::int as day,
         ('2026-12-05 00:00:00+05:30'::timestamptz
           + make_interval(days => d.day::int, hours => c.hour)) as starts_at
  from courses c
  cross join generate_series(0, 13) as d(day)
)
insert into public.live_sessions (
  id, batch_id, subject_id, chapter_id, teacher_id, title, description,
  starts_at, ends_at, provider, youtube_video_id, status, recording_lesson_id
)
select md5('ab-demo-live:' || s.batch_id || ':' || s.day)::uuid,
       s.batch_id,
       s.subject_id,
       case when s.is_free then l.chapter_id
            else md5('ab-demo-chapter:' || s.course_id)::uuid end,
       '7e000000-0000-4000-8000-000000000010',
       'Live class · ' || v.topic,
       'Demo class: joining plays the recorded lecture.',
       s.starts_at,
       s.starts_at + interval '1 hour',
       'youtube',
       v.video_ref,
       'SCHEDULED',
       case when s.is_free then v.lesson_id
            else md5('ab-demo-lesson:' || s.course_id || ':' || v.lesson_id)::uuid end
from slots s
join videos v on v.n = s.day % 4
join public.lessons l on l.id = v.lesson_id
on conflict (id) do nothing;
