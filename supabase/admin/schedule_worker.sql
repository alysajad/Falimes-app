-- Create Vault secrets in the dashboard first:
-- falimees_worker_url: https://YOUR_PROJECT.supabase.co/functions/v1/jobs
-- falimees_worker_secret: the same WORKER_SECRET configured for jobs.
create extension if not exists pg_net with schema extensions;
select cron.schedule('falimees-delivery-and-retention','*/5 * * * *',$job$
 select net.http_post(
  url := (select decrypted_secret from vault.decrypted_secrets where name='falimees_worker_url'),
  headers := jsonb_build_object('Content-Type','application/json','x-worker-secret',
    (select decrypted_secret from vault.decrypted_secrets where name='falimees_worker_secret')),
  body := '{}'::jsonb, timeout_milliseconds := 10000
 );
$job$);
