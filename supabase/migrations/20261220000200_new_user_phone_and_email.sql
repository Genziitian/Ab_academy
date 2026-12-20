-- New accounts: phone stored as +91…, and a verified email always wins.
--
-- A WhatsApp student may type an email into their profile (not verified).
-- If someone later signs in with Google using that email, the profile insert
-- used to hit the unique email index and the whole sign-up failed. The
-- verified address now takes the email; the typed one is cleared, and the
-- student can join the two accounts by adding their WhatsApp number.

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_email text := nullif(lower(coalesce(new.email, '')), '');
  v_phone text := case when coalesce(new.phone, '') = '' then null else '+' || ltrim(new.phone, '+') end;
begin
  if v_email is not null then
    update public.profiles set email = null where email = v_email and id <> new.id;
  end if;
  if v_phone is not null then
    update public.profiles set phone = null where phone = v_phone and id <> new.id;
  end if;

  insert into public.profiles (id, phone, email, full_name, avatar_url, role)
  values (
    new.id,
    v_phone,
    v_email,
    coalesce(new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'name', ''),
    coalesce(new.raw_user_meta_data->>'avatar_url', new.raw_user_meta_data->>'picture'),
    'student'
  )
  on conflict (id) do nothing;

  insert into public.student_profiles (user_id)
  values (new.id)
  on conflict (user_id) do nothing;

  return new;
end;
$function$;
