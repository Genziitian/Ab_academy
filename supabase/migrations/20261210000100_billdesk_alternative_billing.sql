-- Migration 20: BillDesk payments in the AB Academy app, offered beside Google
-- Play Billing under Google's user choice billing programme for India.
--
-- When a student picks BillDesk, Play gives the app an external transaction
-- token, which it sends with the order and the student's state (Google
-- requires the state for tax on every sale in India). The `billdesk` Edge Function takes the payment
-- through BillDesk, enrols the student once BillDesk confirms it, and reports
-- the transaction to Google with that token (required within 24 hours).
-- `play_reported_at` records the report; `play_report_error` the last
-- failure, so unreported payments can be retried and seen in the console.

-- ------------------------------------------------------------- orders

alter table public.orders
  add column if not exists provider text not null default 'razorpay',
  add column if not exists billdesk_order_id text,
  add column if not exists billdesk_bd_order_id text,
  add column if not exists billdesk_transaction_id text,
  add column if not exists play_external_token text,
  add column if not exists billing_state text,
  add column if not exists play_reported_at timestamptz,
  add column if not exists play_report_error text;

alter table public.orders drop constraint if exists orders_provider_check;
alter table public.orders
  add constraint orders_provider_check
  check (provider in ('razorpay', 'google_play', 'billdesk'));

do $$ begin
  alter table public.orders add constraint orders_billdesk_order_id_key unique (billdesk_order_id);
exception when duplicate_object or duplicate_table then null; end $$;

do $$ begin
  alter table public.orders add constraint orders_billdesk_transaction_id_key unique (billdesk_transaction_id);
exception when duplicate_object or duplicate_table then null; end $$;

-- Paid BillDesk orders Google has not been told about yet.
create index if not exists orders_play_unreported_idx
  on public.orders (paid_at)
  where provider = 'billdesk' and status = 'paid' and play_reported_at is null;

-- ------------------------------------------------------------- payments

alter table public.payments
  add column if not exists billdesk_transaction_id text;

do $$ begin
  alter table public.payments add constraint payments_billdesk_transaction_id_key unique (billdesk_transaction_id);
exception when duplicate_object or duplicate_table then null; end $$;
