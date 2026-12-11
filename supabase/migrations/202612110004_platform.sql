-- Supabase-specific resources. Core SQL tests use the preceding migrations.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('private-media','private-media',false,250000,array['image/jpeg'])
on conflict(id) do update set public=false,file_size_limit=250000,allowed_mime_types=array['image/jpeg'];
-- No authenticated storage.object policy: files pass through the audited Edge API.

create extension if not exists pg_cron;
select cron.schedule('falimees-daily-operations','*/15 * * * *','select public.run_daily_jobs()');

create function public.claim_delivery_batch() returns setof public.delivery_outbox
language sql security definer set search_path=public,pg_temp as $$
 update public.delivery_outbox set attempts=attempts+1,available_at=now()+interval '5 minutes'
 where id in(select id from public.delivery_outbox where delivered_at is null and attempts<5 and available_at<=now()
 order by available_at limit 25 for update skip locked) returning *
$$;
revoke execute on function public.claim_delivery_batch() from public,anon,authenticated;
grant execute on function public.claim_delivery_batch() to service_role;
grant all on all tables in schema public to service_role;
grant usage,select on all sequences in schema public to service_role;
notify pgrst,'reload schema';
