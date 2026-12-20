-- A profile's phone number is only ever set from a verified WhatsApp code
-- (sign-in or account-link), so merges by phone can trust it. Students may
-- still change their name and email; the email is checked against other
-- accounts through set_my_profile.

create or replace function public.protect_profile_phone()
returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.phone is distinct from old.phone
     and auth.uid() is not null
     and not public.is_admin() then
    raise exception 'Your WhatsApp number can only be changed with a code'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists protect_profile_phone on public.profiles;
create trigger protect_profile_phone
before update on public.profiles
for each row execute function public.protect_profile_phone();

-- Saves the signed-in student's profile in one call: name, optional email,
-- one class category and any number of track categories.
-- Returns 'ok', or 'email_taken' when another account already uses that
-- email (the student should sign in with that account and add their
-- WhatsApp number there).
create or replace function public.set_my_profile(
  p_full_name text,
  p_email text,
  p_category_ids uuid[]
)
returns text
language plpgsql security definer set search_path = public, auth as $$
declare
  me uuid := auth.uid();
  v_email text := nullif(lower(trim(coalesce(p_email, ''))), '');
  v_name text := nullif(trim(coalesce(p_full_name, '')), '');
  v_class smallint;
  v_classes int;
begin
  if me is null then
    raise exception 'Please sign in again' using errcode = '42501';
  end if;
  if v_name is null or length(v_name) > 80 then
    raise exception 'Please enter your name' using errcode = '22023';
  end if;
  if v_email is not null and v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'Please enter a valid email' using errcode = '22023';
  end if;

  if v_email is not null and exists (
    select 1 from auth.users u where lower(u.email) = v_email and u.id <> me
  ) then
    return 'email_taken';
  end if;

  select count(*), max(class_level) into v_classes, v_class
  from public.categories
  where id = any(coalesce(p_category_ids, '{}')) and kind = 'class' and is_active;
  if v_classes <> 1 then
    raise exception 'Please choose your class' using errcode = '22023';
  end if;

  -- Keep the account's own sign-in email if it has one.
  update public.profiles
  set full_name = v_name,
      email = coalesce((select u.email from auth.users u where u.id = me and u.email is not null and u.email <> ''), v_email, email),
      updated_at = now()
  where id = me;

  delete from public.student_categories where user_id = me;
  insert into public.student_categories (user_id, category_id)
  select me, c.id from public.categories c
  where c.id = any(p_category_ids) and c.is_active
  on conflict do nothing;

  insert into public.student_profiles (user_id, class_level)
  values (me, case when v_class between 9 and 12 then v_class end)
  on conflict (user_id) do update
    set class_level = coalesce(excluded.class_level, student_profiles.class_level),
        updated_at = now();

  return 'ok';
end;
$$;

revoke all on function public.set_my_profile(text, text, uuid[]) from public, anon;
grant execute on function public.set_my_profile(text, text, uuid[]) to authenticated;

-- Phone matches for merging come only from verified numbers.
create or replace function public.user_id_by_phone(p_phone text, p_except uuid default null)
returns uuid
language sql stable security definer set search_path = public, auth as $$
  select u.id from auth.users u
  where u.phone = ltrim(p_phone, '+')
    and u.phone_confirmed_at is not null
    and (p_except is null or u.id <> p_except)
  limit 1;
$$;
revoke all on function public.user_id_by_phone(text, uuid) from public, anon, authenticated;
grant execute on function public.user_id_by_phone(text, uuid) to service_role;
