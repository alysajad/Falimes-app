-- Expand the bundled avatar catalog without changing photo ownership or contact validation.
alter table public.profiles drop constraint profiles_avatar_id_check;
alter table public.profiles add constraint profiles_avatar_id_check check(avatar_id in ('woman','woman_bun','woman_bob','man','man_curls','man_beard','neutral','neutral_crop','neutral_wrap'));

create or replace function public.app_command(p_action text,p_payload jsonb,p_request_id uuid) returns jsonb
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
 perform public.require_true(avatar is null or avatar in ('woman','woman_bun','woman_bob','man','man_curls','man_beard','neutral','neutral_crop','neutral_wrap'),'VALIDATION: choose an available avatar.');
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
notify pgrst,'reload schema';
