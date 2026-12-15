-- Migration 19: Google Play Billing, for the AB Academy app and the separate
-- study app.
--
-- A course is on sale through Play once staff give it a Play product id: the
-- id of a one-time ("in-app") product created in Play Console → Monetize →
-- Products → In-app products. The app lists only courses that have one, and
-- always shows Play's own price.
--
--   update public.courses set play_product_id = 'course_physics_12'
--   where id = '…';
--
-- Purchases are recorded by the `play-billing` Edge Function after Google
-- confirms them: an order (provider 'google_play'), a payment row and the
-- enrolment, the same records a Razorpay sale leaves. The purchase token is
-- unique, so one Play purchase can never unlock a course twice or for a
-- second account. Students still cannot write any of these (RLS).

-- ------------------------------------------------------------- courses

alter table public.courses
  add column if not exists play_product_id text;

do $$ begin
  alter table public.courses
    add constraint courses_play_product_id_key unique (play_product_id);
exception when duplicate_object or duplicate_table then null; end $$;

do $$ begin
  -- Play's rule for product ids: lowercase letters, digits, _ and ., starting
  -- with a letter or digit, at most 139 characters.
  alter table public.courses
    add constraint courses_play_product_id_format
    check (play_product_id ~ '^[a-z0-9][a-z0-9._]{0,138}$');
exception when duplicate_object then null; end $$;

-- ------------------------------------------------------------- orders

alter table public.orders
  add column if not exists provider text not null default 'razorpay',
  add column if not exists play_purchase_token text,
  add column if not exists play_order_id text,
  add column if not exists play_package text;

do $$ begin
  alter table public.orders
    add constraint orders_provider_check check (provider in ('razorpay', 'google_play'));
exception when duplicate_object then null; end $$;

do $$ begin
  alter table public.orders
    add constraint orders_play_purchase_token_key unique (play_purchase_token);
exception when duplicate_object or duplicate_table then null; end $$;

alter table public.payments
  add column if not exists play_order_id text;

do $$ begin
  alter table public.payments
    add constraint payments_play_order_id_key unique (play_order_id);
exception when duplicate_object or duplicate_table then null; end $$;

-- ------------------------------------------------------------- refunds

-- Revokes the course for a Play purchase Google reports as voided (refunded,
-- charged back or cancelled). Called by `play-billing` with the service role.
create or replace function public.revoke_play_order(p_purchase_token text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  o record;
begin
  select id, student_id, course_id into o
  from orders
  where play_purchase_token = p_purchase_token and status <> 'refunded';
  if not found then
    return null;
  end if;

  update orders set status = 'refunded' where id = o.id;
  update payments set status = 'refunded' where order_id = o.id;

  if o.student_id is not null then
    update enrollments
    set status = 'refunded'
    where student_id = o.student_id and course_id = o.course_id and status = 'active';
  end if;
  return o.id;
end;
$$;

revoke all on function public.revoke_play_order(text) from public, anon, authenticated;
grant execute on function public.revoke_play_order(text) to service_role;
