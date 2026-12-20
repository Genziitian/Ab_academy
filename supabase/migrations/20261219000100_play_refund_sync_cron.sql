-- Migration 21: run the Google Play refund check every night.
--
-- `play-billing` with {"action":"sync_refunds"} asks Google for purchases
-- refunded, charged back or cancelled in the last 29 days and removes those
-- courses (revoke_play_order). It runs at 22:00 UTC (03:30 IST).
--
-- The call authenticates with the service-role key, kept in Supabase Vault
-- as `service_role_key` (added once by hand, never in a migration):
--   select vault.create_secret('<service role key>', 'service_role_key');

create extension if not exists pg_cron;
create extension if not exists pg_net with schema extensions;

select cron.unschedule(jobid) from cron.job where jobname = 'play-refund-sync';

select cron.schedule(
  'play-refund-sync',
  '0 22 * * *',
  $job$
  select net.http_post(
    url := 'https://wjohjdeoitompidjvxgb.supabase.co/functions/v1/play-billing',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'service_role_key')
    ),
    body := '{"action":"sync_refunds"}'::jsonb
  );
  $job$
);
