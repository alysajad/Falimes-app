-- Profile appearance and international phone-format validation.
-- No public storage URLs: uploaded profile photos use the existing private-media authorization path.
alter table public.profiles
 add column gender text check(gender in ('female','male','non_binary','prefer_not_to_say')),
 add column avatar_id text check(avatar_id in ('woman','man','neutral')),
 add column profile_photo_id uuid references public.attachments(id),
 add column emergency_name text not null default '',
 add column emergency_phone text not null default '';
alter table public.profiles add constraint one_profile_picture check(avatar_id is null or profile_photo_id is null);
alter table public.attachments drop constraint attachments_purpose_check;
alter table public.attachments add constraint attachments_purpose_check check(purpose in ('identity','payment','record','expense','avatar'));

create function public.international_phone(p_value text) returns text language plpgsql immutable set search_path=public,pg_temp as $$
declare value text:=regexp_replace(trim(coalesce(p_value,'')),'[[:space:]()-]','','g'); begin
 perform public.require_true(value ~ '^\+[1-9][0-9]{7,14}$','VALIDATION: include + and country code (8-15 digits).');
 return value;
end $$;

-- Old RPC remains callable only by its owner, via this wrapper.
alter function public.app_command(text,jsonb,uuid) rename to app_command_before_profile;
revoke all on function public.app_command_before_profile(text,jsonb,uuid) from public,anon,authenticated;
create function public.app_command(p_action text,p_payload jsonb,p_request_id uuid) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare result jsonb; photo uuid; avatar text; g text; begin
 if p_action<>'profile.update' then return public.app_command_before_profile(p_action,p_payload,p_request_id); end if;
 perform public.require_true(public.app_role()='resident' and p_request_id is not null,'FORBIDDEN');
 perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text||p_request_id::text,0));
 -- Let the original command enforce matching payloads and return its recorded result on retries.
 if exists(select 1 from public.command_results where actor_id=auth.uid() and request_id=p_request_id) then
  return public.app_command_before_profile(p_action,p_payload,p_request_id);
 end if;
 perform public.require_true(octet_length(p_payload::text)<=24000,'VALIDATION: request is too large.');
 perform public.international_phone(p_payload->>'phone');
 perform public.international_phone(p_payload->>'emergency_phone');
 if coalesce(p_payload->>'guardian_phone','')<>'' or coalesce(p_payload->>'guardian_name','')<>'' then
  perform public.international_phone(p_payload->>'guardian_phone');
  perform public.require_true(length(trim(p_payload->>'guardian_name'))>0,'VALIDATION: guardian name required.');
 end if;
 perform public.require_true(length(trim(p_payload->>'emergency_name'))>0,'VALIDATION: emergency contact name required.');
 g:=p_payload->>'gender'; avatar:=nullif(p_payload->>'avatar_id',''); photo:=nullif(p_payload->>'profile_photo_id','')::uuid;
 perform public.require_true(g in ('female','male','non_binary','prefer_not_to_say'),'VALIDATION: choose a gender option.');
 perform public.require_true(avatar is null or avatar in ('woman','man','neutral'),'VALIDATION: choose an available avatar.');
 perform public.require_true(avatar is null or photo is null,'VALIDATION: choose one profile picture.');
 if photo is not null then
  perform public.require_true(exists(select 1 from public.attachments where id=photo and owner_id=auth.uid() and parent_id=auth.uid() and purpose='avatar' and status='complete'),'FORBIDDEN: select your own completed profile photo.');
 end if;
 result:=public.app_command_before_profile(p_action,p_payload,p_request_id);
 update public.profiles set gender=g,avatar_id=avatar,profile_photo_id=photo,
 phone=public.international_phone(p_payload->>'phone'),
 emergency_name=trim(p_payload->>'emergency_name'),emergency_phone=public.international_phone(p_payload->>'emergency_phone'),
 emergency_contact=trim(p_payload->>'emergency_name')||' · '||public.international_phone(p_payload->>'emergency_phone'),
 guardian_phone=case when coalesce(p_payload->>'guardian_phone','')='' then '' else public.international_phone(p_payload->>'guardian_phone') end
 where id=auth.uid();
 -- Replaced photos become unreadable immediately and are removed by the existing privacy worker.
 insert into public.deletion_manifest(subject_id,kind,object_path,reason)
 select id,'attachment',object_path,'Profile photo replaced' from public.attachments
 where owner_id=auth.uid() and purpose='avatar' and status='complete' and id is distinct from photo
 on conflict(subject_id,kind) do nothing;
 update public.attachments set status='deleted' where owner_id=auth.uid() and purpose='avatar' and status='complete' and id is distinct from photo;
 return result;
end $$;
revoke all on function public.app_command(text,jsonb,uuid),public.international_phone(text) from public,anon;
grant execute on function public.app_command(text,jsonb,uuid) to authenticated;

alter function public.reserve_attachment(text,uuid,integer) rename to reserve_attachment_before_profile;
revoke all on function public.reserve_attachment_before_profile(text,uuid,integer) from public,anon,authenticated;
create function public.reserve_attachment(p_purpose text,p_parent uuid,p_bytes integer) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare aid uuid:=gen_random_uuid(); path text; selected uuid; begin
 if p_purpose<>'avatar' then return public.reserve_attachment_before_profile(p_purpose,p_parent,p_bytes); end if;
 perform public.require_true(public.app_role()='resident' and p_parent=auth.uid(),'FORBIDDEN');
 perform public.require_true(p_bytes>0 and p_bytes<=150000,'VALIDATION: profile photo is too large.');
 perform pg_advisory_xact_lock(7123302);
 select profile_photo_id into selected from public.profiles where id=auth.uid() for update;
 perform public.require_true((select count(*) from public.attachments where owner_id=auth.uid() and purpose='avatar' and created_at>now()-interval '1 hour')<12,'VALIDATION: wait before uploading more photos.');
 -- Clean abandoned completed uploads while keeping the saved picture intact.
 insert into public.deletion_manifest(subject_id,kind,object_path,reason)
 select id,'attachment',object_path,'Unused profile upload' from public.attachments
 where owner_id=auth.uid() and purpose='avatar' and status='complete' and id is distinct from selected
 on conflict(subject_id,kind) do nothing;
 update public.attachments set status='deleted' where owner_id=auth.uid() and purpose='avatar' and status='complete' and id is distinct from selected;
 perform public.require_true((select count(*) from public.attachments where owner_id=auth.uid() and purpose='avatar' and status='reserved' and expires_at>now())<2,'CONFLICT: another photo upload is in progress.');
 perform public.require_true((select coalesce(sum(bytes),0) from public.attachments where status='complete' or(status='reserved' and expires_at>now()) or(status='deleted' and exists(select 1 from public.deletion_manifest m where m.subject_id=attachments.id and m.kind='attachment' and m.purged_at is null)))+p_bytes<900000000,'QUOTA_REACHED: new uploads are paused.');
 path:='avatar/'||aid::text||'.jpg';
 -- Null property_id prevents managers from seeing photo metadata in scoped snapshots.
 insert into public.attachments(id,owner_id,purpose,parent_id,object_path,bytes) values(aid,auth.uid(),'avatar',auth.uid(),path,p_bytes);
 return jsonb_build_object('id',aid,'path',path);
end $$;
revoke all on function public.reserve_attachment(text,uuid,integer) from public,anon;
grant execute on function public.reserve_attachment(text,uuid,integer) to authenticated;

-- Active profile photos stay available; abandoned uploads expire after one day.
alter function public.expired_media_batch() rename to expired_media_before_profile;
revoke all on function public.expired_media_before_profile() from public,anon,authenticated,service_role;
create function public.expired_media_batch() returns setof public.attachments language sql security definer set search_path=public,pg_temp as $$
 select * from public.expired_media_before_profile() where purpose<>'avatar'
 union all
 select a.* from public.attachments a where a.purpose='avatar' and a.status in ('reserved','complete') and a.created_at<now()-interval '1 day'
 and not exists(select 1 from public.profiles p where p.profile_photo_id=a.id)
 and not exists(select 1 from public.retention_holds h where h.subject_id in(a.id,a.owner_id) and h.until_date>=current_date)
 limit 50
$$;
revoke all on function public.expired_media_batch() from public,anon,authenticated;
grant execute on function public.expired_media_batch() to service_role;

alter function public.begin_account_deletion(uuid,text) rename to begin_account_deletion_before_profile;
revoke all on function public.begin_account_deletion_before_profile(uuid,text) from public,anon,authenticated;
create function public.begin_account_deletion(p_request uuid,p_note text) returns uuid language plpgsql security definer set search_path=public,pg_temp as $$
declare resident uuid; begin
 resident:=public.begin_account_deletion_before_profile(p_request,p_note);
 update public.profiles set gender=null,avatar_id=null,profile_photo_id=null,emergency_name='',emergency_phone='' where id=resident;
 return resident;
end $$;
revoke all on function public.begin_account_deletion(uuid,text) from public,anon;
grant execute on function public.begin_account_deletion(uuid,text) to authenticated;
notify pgrst,'reload schema';
