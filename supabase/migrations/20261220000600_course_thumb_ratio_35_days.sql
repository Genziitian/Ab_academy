-- Course card thumbnail shape, chosen per course in the admin panel.
alter table public.courses
  add column if not exists thumbnail_ratio text not null default '16:9'
  check (thumbnail_ratio in ('16:9', '1:1'));

-- Crash courses: the last 35 days, not 30.
update public.courses
set highlights = array(
      select replace(replace(h, 'last 30 days', 'last 35 days'), 'plan for 30 days', 'plan for 35 days')
      from unnest(highlights) as h
    ),
    description = replace(replace(description, 'last 30 days', 'last 35 days'), '30-day master plan', '35-day master plan')
where slug in ('class-12-physics-crash-course', 'class-12-chemistry-crash-course', 'class-12-maths-crash-course');
