-- Categories managed from the admin panel, students' class and interests,
-- WhatsApp login-code limits, and merging two accounts of one student.
--
-- 1. categories           Classes (Class 9–12) and tracks (Bihar Board,
--                         Reasoning, Competitive exams…). Admin adds, renames,
--                         orders and hides them; the app and site read them
--                         live, so a new one needs no app update.
-- 2. course_categories     Which categories a course belongs to.
-- 3. student_categories    A student's class (exactly one kind='class') and
--                         any tracks they picked.
-- 4. otp_sends / link_codes  Rate limits for WhatsApp codes: 1 minute between
--                         sends, 3 per number per hour (first + 2 resends).
-- 5. merge_accounts()      Moves everything from one account into another
--                         (service role only; the edge function checks the
--                         student proved they own both).

-- ------------------------------------------------------------ categories

create table if not exists public.categories (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name text not null,
  name_hi text,
  kind text not null default 'track' check (kind in ('class', 'track')),
  class_level smallint check (class_level between 1 and 12),
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.categories enable row level security;

drop policy if exists categories_read on public.categories;
create policy categories_read on public.categories
  for select using (is_active or public.is_staff());

drop policy if exists categories_admin_write on public.categories;
create policy categories_admin_write on public.categories
  for all using (public.is_admin()) with check (public.is_admin());

drop trigger if exists categories_updated_at on public.categories;
create trigger categories_updated_at before update on public.categories
  for each row execute function public.set_updated_at();

create table if not exists public.course_categories (
  course_id uuid not null references public.courses (id) on delete cascade,
  category_id uuid not null references public.categories (id) on delete cascade,
  primary key (course_id, category_id)
);
create index if not exists course_categories_category_idx on public.course_categories (category_id);

alter table public.course_categories enable row level security;

drop policy if exists course_categories_read on public.course_categories;
create policy course_categories_read on public.course_categories for select using (true);

drop policy if exists course_categories_admin_write on public.course_categories;
create policy course_categories_admin_write on public.course_categories
  for all using (public.is_admin()) with check (public.is_admin());

create table if not exists public.student_categories (
  user_id uuid not null references public.profiles (id) on delete cascade,
  category_id uuid not null references public.categories (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, category_id)
);
create index if not exists student_categories_category_idx on public.student_categories (category_id);

alter table public.student_categories enable row level security;

drop policy if exists student_categories_own_read on public.student_categories;
create policy student_categories_own_read on public.student_categories
  for select using (user_id = auth.uid() or public.is_staff());

drop policy if exists student_categories_own_insert on public.student_categories;
create policy student_categories_own_insert on public.student_categories
  for insert with check (user_id = auth.uid());

drop policy if exists student_categories_own_delete on public.student_categories;
create policy student_categories_own_delete on public.student_categories
  for delete using (user_id = auth.uid());

-- Seed. Admin can rename, reorder, hide or delete any of these.
insert into public.categories (slug, name, name_hi, kind, class_level, sort_order) values
  ('class-9',  'Class 9',  'कक्षा 9',  'class', 9,  10),
  ('class-10', 'Class 10', 'कक्षा 10', 'class', 10, 20),
  ('class-11', 'Class 11', 'कक्षा 11', 'class', 11, 30),
  ('class-12', 'Class 12', 'कक्षा 12', 'class', 12, 40),
  ('bihar-board', 'Bihar Board', 'बिहार बोर्ड', 'track', null, 110),
  ('reasoning', 'Reasoning', 'रीज़निंग', 'track', null, 120),
  ('competitive-exams', 'Competitive exams', 'प्रतियोगी परीक्षाएँ', 'track', null, 130)
on conflict (slug) do nothing;

-- Existing courses belong to their class.
insert into public.course_categories (course_id, category_id)
select c.id, k.id
from public.courses c
join public.categories k on k.kind = 'class' and k.class_level = c.class_level
on conflict do nothing;

-- ------------------------------------------------------ WhatsApp code limits

-- One row per WhatsApp code sent (login hook and account linking).
create table if not exists public.otp_sends (
  id bigint generated always as identity primary key,
  phone text not null,
  purpose text not null default 'login',
  sent_at timestamptz not null default now()
);
create index if not exists otp_sends_phone_time_idx on public.otp_sends (phone, sent_at desc);
alter table public.otp_sends enable row level security; -- no policies: service role only

-- Codes for "add my WhatsApp number" from Profile (not a login).
create table if not exists public.link_codes (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  phone text not null,
  code_hash text not null,
  attempts smallint not null default 0,
  expires_at timestamptz not null
);
alter table public.link_codes enable row level security; -- service role only

-- Housekeeping: keep a week of send history.
create or replace function public.prune_otp_sends()
returns void language sql security definer set search_path = public as $$
  delete from public.otp_sends where sent_at < now() - interval '7 days';
  delete from public.link_codes where expires_at < now() - interval '1 day';
$$;
revoke all on function public.prune_otp_sends() from public, anon, authenticated;

-- ------------------------------------------------------ account merging

-- The account (other than p_except) that signs in with this phone, if any.
-- auth.users keeps phones without '+'; profiles keep them with it.
create or replace function public.user_id_by_phone(p_phone text, p_except uuid default null)
returns uuid
language sql stable security definer set search_path = public, auth as $$
  select u.id from auth.users u
  where u.phone = ltrim(p_phone, '+')
    and (p_except is null or u.id <> p_except)
  union
  select p.id from public.profiles p
  where p.phone in (ltrim(p_phone, '+'), '+' || ltrim(p_phone, '+'))
    and (p_except is null or p.id <> p_except)
  limit 1;
$$;
revoke all on function public.user_id_by_phone(text, uuid) from public, anon, authenticated;
grant execute on function public.user_id_by_phone(text, uuid) to service_role;

-- Moves everything p_drop owns into p_keep. The caller then deletes the
-- p_drop auth user. Only student accounts are merged.
create or replace function public.merge_accounts(p_keep uuid, p_drop uuid)
returns void
language plpgsql security definer set search_path = public, auth as $$
declare
  keep_p public.profiles;
  drop_p public.profiles;
begin
  if p_keep is null or p_drop is null or p_keep = p_drop then
    raise exception 'merge_accounts: two different accounts are needed';
  end if;
  select * into keep_p from public.profiles where id = p_keep for update;
  select * into drop_p from public.profiles where id = p_drop for update;
  if keep_p.id is null or drop_p.id is null then
    raise exception 'merge_accounts: account not found';
  end if;
  if drop_p.role <> 'student' or keep_p.role <> 'student' then
    raise exception 'merge_accounts: only student accounts can be merged';
  end if;
  -- An email + password login cannot move to another account (it is the
  -- account's own address); those merges are done by support.
  if exists (select 1 from auth.identities where user_id = p_drop and provider = 'email') then
    raise exception 'merge_accounts: the other account signs in with email and password';
  end if;
  -- Google (and other provider) logins move, so they keep opening this account.
  update auth.identities set user_id = p_keep
    where user_id = p_drop and provider not in ('email', 'phone');

  -- Enrolments: one row per course; an active one wins.
  update public.enrollments k set status = 'active'
  from public.enrollments d
  where k.student_id = p_keep and d.student_id = p_drop
    and d.course_id = k.course_id and d.status = 'active' and k.status <> 'active';
  delete from public.enrollments d
  using public.enrollments k
  where d.student_id = p_drop and k.student_id = p_keep and k.course_id = d.course_id;
  update public.enrollments set student_id = p_keep where student_id = p_drop;

  -- Rows that simply move.
  update public.orders set student_id = p_keep where student_id = p_drop;
  update public.tickets set student_id = p_keep where student_id = p_drop;
  update public.tickets set assigned_to = p_keep where assigned_to = p_drop;
  update public.ticket_messages set author_id = p_keep where author_id = p_drop;
  update public.lesson_comments set author_id = p_keep where author_id = p_drop;
  update public.lesson_comments set resolved_by = p_keep where resolved_by = p_drop;
  update public.community_messages set author_id = p_keep where author_id = p_drop;
  update public.device_tokens set user_id = p_keep where user_id = p_drop;
  update public.deletion_requests set user_id = p_keep where user_id = p_drop;
  update public.notifications set audience_student_id = p_keep where audience_student_id = p_drop;
  update public.popups set audience_student_id = p_keep where audience_student_id = p_drop;

  -- Rows with a per-student key: keep the existing one, move the rest.
  delete from public.notification_reads d using public.notification_reads k
    where d.student_id = p_drop and k.student_id = p_keep and k.notification_id = d.notification_id;
  update public.notification_reads set student_id = p_keep where student_id = p_drop;

  delete from public.popup_views d using public.popup_views k
    where d.student_id = p_drop and k.student_id = p_keep and k.popup_id = d.popup_id;
  update public.popup_views set student_id = p_keep where student_id = p_drop;

  delete from public.community_members d using public.community_members k
    where d.student_id = p_drop and k.student_id = p_keep and k.community_id = d.community_id;
  update public.community_members set student_id = p_keep where student_id = p_drop;

  delete from public.lesson_feedback d using public.lesson_feedback k
    where d.student_id = p_drop and k.student_id = p_keep and k.lesson_id = d.lesson_id;
  update public.lesson_feedback set student_id = p_keep where student_id = p_drop;

  insert into public.student_categories (user_id, category_id)
    select p_keep, category_id from public.student_categories where user_id = p_drop
    on conflict do nothing;
  -- Only one class: if both had one, the kept account's class stays.
  delete from public.student_categories sc using public.categories c
    where sc.user_id = p_keep and c.id = sc.category_id and c.kind = 'class'
      and exists (
        select 1 from public.student_categories s2 join public.categories c2 on c2.id = s2.category_id
        where s2.user_id = p_keep and c2.kind = 'class' and s2.created_at < sc.created_at
      );

  update public.student_profiles k set
    class_level = coalesce(k.class_level, d.class_level),
    board = coalesce(nullif(k.board, ''), d.board),
    medium = coalesce(k.medium, d.medium),
    stream = coalesce(k.stream, d.stream),
    school = coalesce(k.school, d.school)
  from public.student_profiles d
  where k.user_id = p_keep and d.user_id = p_drop;

  -- Profile: fill what the kept account lacks. Unique columns are cleared on
  -- the dropped account first.
  update public.profiles set phone = null, email = null where id = p_drop;
  update public.profiles set
    full_name = coalesce(nullif(full_name, ''), drop_p.full_name),
    avatar_url = coalesce(avatar_url, drop_p.avatar_url),
    phone = coalesce(phone, drop_p.phone),
    email = coalesce(email, drop_p.email)
  where id = p_keep;
end;
$$;
revoke all on function public.merge_accounts(uuid, uuid) from public, anon, authenticated;
grant execute on function public.merge_accounts(uuid, uuid) to service_role;
