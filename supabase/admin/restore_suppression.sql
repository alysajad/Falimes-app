-- ISOLATED RECOVERY PROJECT ONLY. Merge the latest deletion manifest before running.
-- Keep Auth/email/push/public access disabled throughout restoration.
begin;
update public.profiles p set status='deleted',full_name='Deleted resident',email=p.id::text||'@deleted.invalid',phone='',address='',birth_date=null,verified_birth_date=null,
 emergency_contact='',guardian_name='',guardian_phone='',guardian_consent='',guardian_verified=false,identity_status='pending',
 gender=null,avatar_id=null,profile_photo_id=null,emergency_name='',emergency_phone=''
where exists(select 1 from public.deletion_manifest m where m.subject_id=p.id and m.kind='profile');
delete from public.device_tokens where user_id in(select subject_id from public.deletion_manifest where kind='profile');
delete from public.command_results where actor_id in(select subject_id from public.deletion_manifest where kind='profile');
update public.attachments set status='deleted' where id in(select subject_id from public.deletion_manifest where kind='attachment');
-- Force Storage suppression to run again after restored objects have been uploaded.
update public.deletion_manifest set purged_at=null where kind='attachment';
-- Re-enqueue restored Auth accounts for actual deletion by the worker.
do $$ declare m public.deletion_manifest; restored_request_id uuid; begin
 for m in select * from public.deletion_manifest where kind='profile' loop
  if not exists(select 1 from public.profiles where id=m.subject_id) then continue; end if;
  select id into restored_request_id from public.records where kind='deletion' and resident_id=m.subject_id order by created_at desc limit 1;
  if restored_request_id is null then
   insert into public.records(kind,resident_id,title,status,details,admin_only,created_by)
   values('deletion',m.subject_id,'Restore suppression','processing','{}',true,m.subject_id) returning id into restored_request_id;
  end if;
  insert into public.deletion_jobs(request_id,resident_id,status) values(restored_request_id,m.subject_id,'pending_auth')
  on conflict(request_id) do update set status='pending_auth';
 end loop;
end $$;
update public.records r set title='Retained record reference',details=case when kind='rating' then jsonb_build_object('score',details->'score') else '{}'::jsonb end
 where exists(select 1 from public.deletion_manifest m where m.subject_id=r.id and m.kind='record');
delete from public.messages where record_id in(select subject_id from public.deletion_manifest where kind='record');
select public.run_retention_redaction();
commit;
-- Run the privacy worker, reconcile remaining objects, and confirm Auth removals before enabling access.
