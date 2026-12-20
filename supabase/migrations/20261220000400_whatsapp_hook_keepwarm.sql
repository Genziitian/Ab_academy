-- Supabase Auth waits at most 5 seconds for the Send SMS hook. A cold Edge
-- Function can take longer to boot, so ping it every 3 minutes to keep it
-- warm. The unsigned ping is refused (401) without doing anything.
select cron.unschedule('whatsapp-otp-keepwarm')
where exists (select 1 from cron.job where jobname = 'whatsapp-otp-keepwarm');

select cron.schedule(
  'whatsapp-otp-keepwarm',
  '*/3 * * * *',
  $job$
  select net.http_post(
    url := 'https://wjohjdeoitompidjvxgb.supabase.co/functions/v1/whatsapp-otp',
    headers := jsonb_build_object('Content-Type', 'application/json'),
    body := '{}'::jsonb,
    timeout_milliseconds := 10000
  );
  $job$
);
