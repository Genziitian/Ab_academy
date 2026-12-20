-- Allow a tall poster shape (5:7) for course pictures, and use the
-- December crash-course posters as the thumbnails of the three batches.
alter table public.courses drop constraint if exists courses_thumbnail_ratio_check;
alter table public.courses
  add constraint courses_thumbnail_ratio_check
  check (thumbnail_ratio in ('16:9', '1:1', '5:7'));

update public.courses c
set thumbnail_url = 'https://wjohjdeoitompidjvxgb.supabase.co/storage/v1/object/public/course-thumbnails/courses/poster-' || p.name || '-dec26.jpg',
    thumbnail_ratio = '5:7'
from (values
  ('class-12-maths-crash-course', 'maths'),
  ('class-12-chemistry-crash-course', 'chemistry'),
  ('class-12-physics-crash-course', 'physics')
) as p(slug, name)
where c.slug = p.slug;
