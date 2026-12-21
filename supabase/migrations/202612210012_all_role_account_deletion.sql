-- Every signed-in role can request deletion without contacting support.
-- Keep old RPC implementations private; no client-supplied target is trusted.
alter function public.app_command(text,jsonb,uuid) rename to app_command_before_deletion;
revoke all on function public.app_command_before_deletion(text,jsonb,uuid) from public,anon,authenticated;
create function public.app_command(p_action text,p_payload jsonb,p_request_id uuid) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare uid uuid:=auth.uid(); person public.profiles; previous public.command_results; request uuid; result jsonb; begin
 if p_action is distinct from 'record.create' or p_payload->>'kind' is distinct from 'deletion' then
  return public.app_command_before_deletion(p_action,p_payload,p_request_id);
 end if;
 perform public.require_true(public.app_role() in ('resident','manager','admin') and p_request_id is not null,'FORBIDDEN: active verified account and required MFA needed.');
 perform public.require_true(octet_length(p_payload::text)<=24000,'VALIDATION: request is too large.');
 perform public.require_true(nullif(p_payload->>'resident_id','') is null or p_payload->>'resident_id'=uid::text,'FORBIDDEN: request deletion of your own account only.');
 perform pg_advisory_xact_lock(hashtextextended(uid::text||p_request_id::text,0));
 select * into previous from public.command_results where actor_id=uid and request_id=p_request_id;
 if found then
  perform public.require_true(previous.action=p_action and previous.payload=p_payload,'CONFLICT: request ID already used.');
  return previous.result;
 end if;
 perform public.require_true((select count(*) from public.command_results where actor_id=uid and created_at>now()-interval '1 minute')<90,'VALIDATION: please wait a minute before submitting more requests.');
 -- Serialise repeated submissions even with different request IDs.
 perform pg_advisory_xact_lock(hashtextextended('account-deletion:'||uid::text,0));
 select * into person from public.profiles where id=uid;
 select id into request from public.records where kind='deletion' and resident_id=uid and created_by=uid and status in ('submitted','processing','needs_information') order by created_at limit 1;
 if request is null then
  insert into public.records(kind,property_id,resident_id,title,status,details,admin_only,created_by)
   values('deletion',person.property_id,uid,'Account deletion request','submitted',jsonb_build_object('body',coalesce(p_payload->'details'->>'body','')),true,uid) returning id into request;
  perform public.notify_staff(person.property_id,true,'Account deletion request',request);
  insert into public.audit_events(actor_id,action,record_id) values(uid,'account.deletion_requested',request);
 end if;
 result:=jsonb_build_object('id',request);
 insert into public.command_results(actor_id,request_id,action,payload,result) values(uid,p_request_id,p_action,p_payload,result);
 return result;
end $$;
revoke all on function public.app_command(text,jsonb,uuid) from public,anon;
grant execute on function public.app_command(text,jsonb,uuid) to authenticated;

create or replace function public.can_record(r public.records) returns boolean language sql stable security definer set search_path=public,pg_temp as $$
 select public.is_admin() or
 (public.app_role() in ('resident','manager') and r.kind='deletion' and r.resident_id=auth.uid() and r.created_by=auth.uid()) or
 (public.app_role()='manager' and public.is_staff(r.property_id) and not r.admin_only and r.kind not in ('rating','deletion')) or
 (public.app_role()='resident' and ((r.resident_id=auth.uid() and r.kind not in ('feedback')) or
 (r.kind='content' and r.status='published' and (r.property_id is null or public.can_property(r.property_id)))))
$$;

-- Extend the existing anonymization/job flow to staff. The public wrapper also
-- clears newer avatar/gender/contact columns. All callers still require admin MFA.
create or replace function public.begin_account_deletion_before_profile(p_request uuid,p_note text) returns uuid
language plpgsql security definer set search_path=public,pg_temp as $$
declare r public.records; p public.profiles; begin
 perform public.require_true(public.is_admin() and length(trim(p_note))>=5,'FORBIDDEN: identity confirmation and retained-record explanation required.');
 -- Same lock as profile.access so suspension and erasure cannot remove both admins.
 perform pg_advisory_xact_lock(7123301);
 select * into r from public.records where id=p_request and kind='deletion' for update;
 select * into p from public.profiles where id=r.resident_id for update;
 perform public.require_true(p.id is not null and r.created_by=p.id,'VALIDATION: self-requested account deletion required.');
 if exists(select 1 from public.deletion_jobs where request_id=r.id) then return p.id; end if;
 perform public.require_true(not(p.role='admin' and p.status='active' and (select count(*) from public.profiles where role='admin' and status='active')<=1),'CONFLICT: complete administrator handover before erasure.');
 perform public.require_true(not exists(select 1 from public.stays where resident_id=p.id and status in ('active','reserved')),'VALIDATION: record checkout or cancel the reservation first. Dues do not need to be cleared.');
 perform public.require_true((select (value->>'approved')::boolean from public.app_settings where key='retention_policy'),'VALIDATION: configure the client-approved retention policy first.');
 perform public.require_true(not exists(select 1 from public.retention_holds where subject_id=p.id and until_date>=current_date),'VALIDATION: a client-authorized retention hold requires review before erasure.');
 update public.profiles set status='deleted',full_name=case when role='resident' then 'Deleted resident' else 'Deleted account' end,email=id::text||'@deleted.invalid',phone='',address='',birth_date=null,verified_birth_date=null,
 emergency_contact='',guardian_name='',guardian_phone='',guardian_consent='',guardian_verified=false,identity_status='pending' where id=p.id;
 delete from public.manager_properties where user_id=p.id;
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
revoke all on function public.begin_account_deletion_before_profile(uuid,text) from public,anon,authenticated;
notify pgrst,'reload schema';

-- Optional profile portraits have no business-retention purpose. Revoke their
-- access now and queue physical removal, including an interrupted upload.
create or replace function public.begin_account_deletion(p_request uuid,p_note text) returns uuid
language plpgsql security definer set search_path=public,pg_temp as $$
declare subject uuid; begin
 subject:=public.begin_account_deletion_before_profile(p_request,p_note);
 update public.profiles set gender=null,avatar_id=null,profile_photo_id=null,emergency_name='',emergency_phone='' where id=subject;
 insert into public.deletion_manifest(subject_id,kind,object_path,reason)
 select id,'attachment',object_path,'Account profile photo erased' from public.attachments
 where owner_id=subject and purpose='avatar' and status in ('complete','reserved')
 on conflict(subject_id,kind) do nothing;
 update public.attachments set status='deleted' where owner_id=subject and purpose='avatar' and status in ('complete','reserved');
 return subject;
end $$;
revoke all on function public.begin_account_deletion(uuid,text) from public,anon;
grant execute on function public.begin_account_deletion(uuid,text) to authenticated;
