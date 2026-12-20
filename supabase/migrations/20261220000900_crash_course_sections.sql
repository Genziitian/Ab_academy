-- The crash courses are organised by what the poster promises, not by
-- textbook chapter: every course gets the same six sections, and lectures
-- are added under them from the admin panel. The old chapter list is
-- dropped (its lectures were already removed; a backup was kept).
delete from public.chapters
where subject_id in (
  'ba000000-0000-4000-8000-000000000012', -- Physics crash course
  'ba000000-0000-4000-8000-000000000017', -- Chemistry crash course
  'ba000000-0000-4000-8000-000000000018', -- Maths crash course
  'ba000000-0000-4000-8000-0000000000f1'  -- free demo course (hidden)
);

insert into public.chapters (subject_id, title, sort_order)
select s.id, x.title, x.ord
from (values
  ('ba000000-0000-4000-8000-000000000012'::uuid),
  ('ba000000-0000-4000-8000-000000000017'::uuid),
  ('ba000000-0000-4000-8000-000000000018'::uuid)
) as s(id)
cross join (values
  (1, 'Chapter-wise Classes'),
  (2, 'Important Topics'),
  (3, 'Objective Questions'),
  (4, '35-Day Study Plan'),
  (5, '2-Mark Questions'),
  (6, '5-Mark Questions')
) as x(ord, title);
