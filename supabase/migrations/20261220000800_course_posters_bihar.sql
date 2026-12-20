-- Replace the crash-course thumbnails with the "Class 12 Bihar Board ... Special" posters.
update public.courses c
set thumbnail_url = 'https://wjohjdeoitompidjvxgb.supabase.co/storage/v1/object/public/course-thumbnails/courses/poster-' || p.name || '-bihar-v2.jpg',
    thumbnail_ratio = '5:7'
from (values
  ('class-12-maths-crash-course', 'maths'),
  ('class-12-chemistry-crash-course', 'chemistry'),
  ('class-12-physics-crash-course', 'physics')
) as p(slug, name)
where c.slug = p.slug;
