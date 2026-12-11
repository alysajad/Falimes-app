-- No Auth foreign key on profiles: financial references survive account erasure.
-- Every privilege on these additional resources is explicit.
create table public.task_templates (
 id uuid primary key default gen_random_uuid(), source_id uuid not null unique references public.records,
 property_id uuid not null references public.properties, title text not null, details jsonb not null,
 cadence_days integer not null check(cadence_days in (1,7)), next_due timestamptz not null,
 active boolean not null default true, created_by uuid not null references public.profiles
);
create table public.retention_holds (
 subject_id uuid primary key, reason text not null, approved_by uuid not null references public.profiles,
 until_date date not null, created_at timestamptz not null default now()
);
create table public.deletion_manifest (
 id bigint generated always as identity primary key, subject_id uuid not null, kind text not null,
 object_path text, purged_at timestamptz, reason text not null, created_at timestamptz not null default now(),
 unique(subject_id,kind)
);
create table public.deletion_jobs (
 request_id uuid primary key references public.records, resident_id uuid not null references public.profiles,
 status text not null default 'pending_auth', created_at timestamptz not null default now()
);
alter table public.task_templates enable row level security;
alter table public.retention_holds enable row level security;
alter table public.deletion_manifest enable row level security;
alter table public.deletion_jobs enable row level security;
revoke all on public.task_templates,public.retention_holds,public.deletion_manifest,public.deletion_jobs from anon,authenticated;
grant select on public.task_templates,public.retention_holds,public.deletion_manifest,public.deletion_jobs to authenticated;
create policy template_read on public.task_templates for select to authenticated using(public.is_staff(property_id));
create policy hold_read on public.retention_holds for select to authenticated using(public.is_admin());
create policy manifest_read on public.deletion_manifest for select to authenticated using(public.is_admin());
create policy deletion_job_read on public.deletion_jobs for select to authenticated using(public.is_admin());

create function public.configure_task_repeat(p_id uuid,p_payload jsonb) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare r public.records; days integer:=(p_payload->>'cadence_days')::integer; begin
 select * into r from public.records where id=p_id and kind='task';
 perform public.require_true(public.is_staff(r.property_id) and days in (0,1,7),'FORBIDDEN');
 if days=0 then update public.task_templates set active=false where source_id=p_id;
 else
 insert into public.task_templates(source_id,property_id,title,details,cadence_days,next_due,created_by)
 values(r.id,r.property_id,r.title,r.details-'completed_at'-'completion_note'-'actual_at'-'worker',days,(r.details->>'due_at')::timestamptz+make_interval(days=>days),auth.uid())
 on conflict(source_id) do update set cadence_days=excluded.cadence_days,active=true;
 end if;
 return jsonb_build_object('id',p_id,'ok',true);
end $$;
create function public.run_recurring_tasks() returns integer language plpgsql security definer set search_path=public,pg_temp as $$
declare t public.task_templates; count_created integer:=0; begin
 for t in select * from public.task_templates where active and next_due<=now()+interval '1 day' for update skip locked loop
  -- At most 100 catch-up occurrences per template per invocation; do not skip missed work.
  for i in 1..100 loop
   exit when t.next_due>now()+interval '1 day';
   insert into public.records(kind,property_id,title,status,details,created_by)
   values('task',t.property_id,t.title,'scheduled',t.details||jsonb_build_object('due_at',t.next_due,'template_id',t.id,'source_id',t.source_id),t.created_by);
   t.next_due:=t.next_due+make_interval(days=>t.cadence_days); count_created:=count_created+1;
  end loop;
  update public.task_templates set next_due=t.next_due where id=t.id;
 end loop;
 return count_created;
end $$;

create function public.configure_retention(p_payload jsonb) returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare field_name text; days integer; begin
 perform public.require_true(public.is_admin() and coalesce((p_payload->>'approved')::boolean,false) and length(trim(p_payload->>'approval_reference'))>=5,'VALIDATION: administrator and client approval reference required.');
 foreach field_name in array array['applicant_days','operations_days','payment_proof_days','financial_days','audit_days','backup_days'] loop
  days:=(p_payload->>field_name)::integer;
  perform public.require_true(days between 1 and 36500,'VALIDATION: retention days must be between 1 and 36500.');
 end loop;
 insert into public.app_settings(key,value) values('retention_policy',p_payload||jsonb_build_object('approved_by',auth.uid(),'approved_at',now(),'identity_after_stay_days',90))
 on conflict(key) do update set value=excluded.value;
 return jsonb_build_object('ok',true);
end $$;
create function public.configure_hold(p_payload jsonb) returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
begin
 perform public.require_true(public.is_admin() and length(trim(p_payload->>'note'))>=5,'FORBIDDEN: a documented client-authorized reason is required.');
 perform public.require_true((p_payload->>'until_date')::date>=current_date,'VALIDATION: future hold expiry required.');
 insert into public.retention_holds(subject_id,reason,approved_by,until_date)
 values((p_payload->>'id')::uuid,p_payload->>'note',auth.uid(),(p_payload->>'until_date')::date)
 on conflict(subject_id) do update set reason=excluded.reason,until_date=excluded.until_date,approved_by=excluded.approved_by;
 return jsonb_build_object('ok',true);
end $$;

create function public.begin_account_deletion(p_request uuid,p_note text) returns uuid
language plpgsql security definer set search_path=public,pg_temp as $$
declare r public.records; p public.profiles; begin
 perform public.require_true(public.is_admin() and length(trim(p_note))>=5,'FORBIDDEN: identity confirmation and retained-record explanation required.');
 select * into r from public.records where id=p_request and kind='deletion' for update;
 select * into p from public.profiles where id=r.resident_id and role='resident' for update;
 perform public.require_true(p.id is not null,'VALIDATION: resident deletion request required.');
 if exists(select 1 from public.deletion_jobs where request_id=r.id) then return p.id; end if;
 perform public.require_true(not exists(select 1 from public.stays where resident_id=p.id and status in ('active','reserved')),'VALIDATION: record checkout or cancel the reservation first. Dues do not need to be cleared.');
 perform public.require_true((select (value->>'approved')::boolean from public.app_settings where key='retention_policy'),'VALIDATION: configure the client-approved retention policy first.');
 perform public.require_true(not exists(select 1 from public.retention_holds where subject_id=p.id and until_date>=current_date),'VALIDATION: a client-authorized retention hold requires review before erasure.');
 update public.profiles set status='deleted',full_name='Deleted resident',email=id::text||'@deleted.invalid',phone='',address='',birth_date=null,verified_birth_date=null,
 emergency_contact='',guardian_name='',guardian_phone='',guardian_consent='',guardian_verified=false,identity_status='pending' where id=p.id;
 delete from public.command_results where actor_id=p.id;
 delete from public.device_tokens where user_id=p.id;
 delete from public.delivery_outbox where notification_id in(select id from public.notifications where user_id=p.id);
 delete from public.notifications where user_id=p.id;
 update public.records set status='processing',details=jsonb_build_object('note',p_note),version=version+1,updated_at=now() where id=r.id;
 insert into public.deletion_manifest(subject_id,kind,reason) values(p.id,'profile','Verified account-deletion request') on conflict do nothing;
 insert into public.deletion_jobs(request_id,resident_id) values(r.id,p.id);
 insert into public.audit_events(actor_id,action,record_id) values(auth.uid(),'account.erase_requested',p.id);
 return p.id;
end $$;

-- Returns eligible private objects to the service worker. Mark deleted only after Storage confirms removal.
create function public.expired_media_batch() returns setof public.attachments language sql security definer set search_path=public,pg_temp as $$
 select a.* from public.attachments a join public.profiles p on p.id=a.owner_id
 cross join public.app_settings s
 where s.key='retention_policy' and a.status='complete'
 and not exists(select 1 from public.retention_holds h where h.subject_id in (a.id,a.owner_id) and h.until_date>=current_date)
 and (
  (a.purpose='identity' and not exists(select 1 from public.stays where resident_id=p.id and status in ('active','reserved')) and
   ((p.billing_end is not null and p.billing_end+90<=current_date) or
    (p.billing_anchor is null and (s.value->>'approved')::boolean and a.created_at<now()-make_interval(days=>(s.value->>'applicant_days')::int))))
  or ((s.value->>'approved')::boolean and a.purpose<>'identity' and a.created_at<now()-make_interval(days=>case when a.purpose in ('payment','expense') then (s.value->>'payment_proof_days')::int else (s.value->>'operations_days')::int end))
 ) order by a.created_at limit 50
$$;

create function public.run_retention_redaction() returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare policy jsonb; rec public.records; cutoff timestamptz; begin
 select value into policy from public.app_settings where key='retention_policy';
 if not coalesce((policy->>'approved')::boolean,false) then return; end if;
 -- Idempotency payloads can contain profile data. Audit entries retain sanitized references.
 delete from public.command_results where created_at<now()-interval '30 days';
 cutoff:=now()-make_interval(days=>(policy->>'operations_days')::int);
 for rec in select r.* from public.records r where r.updated_at<cutoff and r.kind<>'content' and r.status in ('closed','resolved','returned','checked_out','completed','cancelled','rejected','submitted') and (r.kind='rating' or r.status<>'submitted')
 and not exists(select 1 from public.retention_holds h where h.subject_id in(r.id,r.resident_id) and h.until_date>=current_date)
 and not exists(select 1 from public.deletion_manifest m where m.subject_id=r.id and m.kind='record') limit 200 for update loop
  insert into public.deletion_manifest(subject_id,kind,reason) values(rec.id,'record','Approved operations retention expired') on conflict do nothing;
  delete from public.messages where record_id=rec.id;
  update public.records set title='Retained record reference',details=case when kind='rating' then jsonb_build_object('score',details->'score') when kind='task' then jsonb_strip_nulls(jsonb_build_object('due_at',details->'due_at','actual_at',details->'actual_at','completed_at',details->'completed_at','category',details->'category')) else '{}'::jsonb end where id=rec.id;
 end loop;
 -- Financial amounts and reconciliation identifiers remain an auditable ledger; expired free text is removed.
 update public.payments set payer='Redacted',note='' where created_at<now()-make_interval(days=>(policy->>'financial_days')::int)
 and not exists(select 1 from public.retention_holds h where h.subject_id in(payments.id,payments.resident_id) and h.until_date>=current_date);
 update public.expenses set payee='',note='',title='Retained financial record' where created_at<now()-make_interval(days=>(policy->>'financial_days')::int)
 and not exists(select 1 from public.retention_holds h where h.subject_id in(expenses.id,expenses.created_by) and h.until_date>=current_date);
 update public.audit_events set details='{}' where created_at<now()-make_interval(days=>(policy->>'audit_days')::int)
 and not exists(select 1 from public.retention_holds h where h.subject_id in(audit_events.record_id,audit_events.actor_id) and h.until_date>=current_date);
end $$;

create function public.operations_status() returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
begin
 perform public.require_true(public.app_role() in ('manager','admin'),'FORBIDDEN');
 return jsonb_build_object('templates',coalesce((select jsonb_agg(to_jsonb(t)) from public.task_templates t where public.is_staff(t.property_id)),'[]'),
 'policy',case when public.is_admin() then (select value from public.app_settings where key='retention_policy') else null end,
 'holds',case when public.is_admin() then coalesce((select jsonb_agg(to_jsonb(h)) from public.retention_holds h),'[]') else '[]'::jsonb end,
 'pending_deletions',case when public.is_admin() then (select count(*) from public.deletion_jobs where status<>'completed') else null end);
end $$;
revoke execute on function public.configure_task_repeat(uuid,jsonb),public.run_recurring_tasks(),public.configure_retention(jsonb),public.configure_hold(jsonb),public.begin_account_deletion(uuid,text),public.expired_media_batch(),public.run_retention_redaction(),public.operations_status() from public,anon,authenticated;
grant execute on function public.begin_account_deletion(uuid,text),public.operations_status() to authenticated;
grant execute on function public.run_recurring_tasks(),public.expired_media_batch(),public.run_retention_redaction() to service_role;
grant all on public.task_templates,public.retention_holds,public.deletion_manifest,public.deletion_jobs to service_role;
grant usage,select on all sequences in schema public to service_role;
notify pgrst,'reload schema';

create function public.authorize_media_removal(p_id uuid,p_note text) returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare a public.attachments; begin
 select * into a from public.attachments where id=p_id;
 -- Lock the profile before removing evidence, matching identity verification's lock.
 perform 1 from public.profiles where id=a.owner_id for update;
 select * into a from public.attachments where id=p_id for update;
 perform public.require_true(public.app_role() in ('resident','admin') and (a.owner_id=auth.uid() or public.is_admin()) and length(trim(p_note))>=3,'FORBIDDEN');
 perform public.require_true(not exists(select 1 from public.retention_holds where subject_id in(a.id,a.owner_id) and until_date>=current_date),'FORBIDDEN: document is under a retention hold.');
 perform public.require_true(a.purpose='identity' and exists(select 1 from public.profiles where id=a.owner_id and identity_status<>'verified'),'FORBIDDEN: verified evidence cannot be replaced.');
 insert into public.audit_events(actor_id,action,record_id,details) values(auth.uid(),'attachment.remove',a.id,jsonb_build_object('note',p_note));
 insert into public.deletion_manifest(subject_id,kind,object_path,reason) values(a.id,'attachment',a.object_path,'Identity document replacement') on conflict do nothing;
 update public.attachments set status='deleted' where id=a.id;
 return jsonb_build_object('path',a.object_path);
end $$;
revoke execute on function public.authorize_media_removal(uuid,text) from public,anon;
grant execute on function public.authorize_media_removal(uuid,text) to authenticated;
