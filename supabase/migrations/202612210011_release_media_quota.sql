-- Keep physical file bytes reserved until removal is confirmed. No data rewrite.
-- The same transaction lock covers both legacy uploads and profile photos.
create or replace function public.reserve_attachment_before_profile(p_purpose text,p_parent uuid,p_bytes integer) returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare pid uuid; rid uuid; ok boolean:=false; total bigint; maximum integer; aid uuid:=gen_random_uuid(); path text; begin
 perform public.require_true(public.app_role() in ('resident','manager','admin'),'FORBIDDEN');
 if p_purpose='identity' then
  select property_id,id into pid,rid from public.profiles where id=auth.uid() and role='resident' and identity_status<>'verified'; ok:=(p_parent=auth.uid() and rid is not null); maximum:=250000;
 elsif p_purpose='payment' then
  select property_id,resident_id into pid,rid from public.payments where id=p_parent and resident_id=auth.uid() and status not in ('verified','reversed');ok:=rid=auth.uid();maximum:=200000;
 elsif p_purpose='record' then
  select property_id,resident_id,public.can_record(records) into pid,rid,ok from public.records where id=p_parent and kind in ('ticket','task','maintenance');maximum:=200000;
 elsif p_purpose='expense' then
  select property_id,created_by,(public.is_admin() or(kind='expense' and public.is_staff(property_id))) into pid,rid,ok from public.expenses where id=p_parent;maximum:=200000;
 end if;
 perform public.require_true(ok and p_bytes>0 and p_bytes<=maximum,'VALIDATION: attachment not permitted or too large.');
 perform pg_advisory_xact_lock(7123302);
 select coalesce(sum(bytes),0) into total from public.attachments where status='complete' or status='reserved' or (status='deleted' and exists(select 1 from public.deletion_manifest m where m.subject_id=attachments.id and m.kind='attachment' and m.purged_at is null));
 perform public.require_true(total+p_bytes<900000000,'QUOTA_REACHED: new uploads are paused. Contact the hostel office.');
 perform public.require_true((select count(*) from public.attachments where parent_id=p_parent and purpose=p_purpose and (status='complete' or(status='reserved' and expires_at>now())))<case when p_purpose in ('identity','record') then 2 else 1 end,'VALIDATION: attachment limit reached.');
 path:=p_purpose||'/'||aid::text||'.jpg';
 insert into public.attachments(id,owner_id,property_id,purpose,parent_id,object_path,bytes) values(aid,coalesce(rid,auth.uid()),pid,p_purpose,p_parent,path,p_bytes);
 return jsonb_build_object('id',aid,'path',path);
end $$;
revoke all on function public.reserve_attachment_before_profile(text,uuid,integer) from public,anon,authenticated;

create or replace function public.reserve_attachment(p_purpose text,p_parent uuid,p_bytes integer) returns jsonb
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
 perform public.require_true((select coalesce(sum(bytes),0) from public.attachments where status='complete' or status='reserved' or(status='deleted' and exists(select 1 from public.deletion_manifest m where m.subject_id=attachments.id and m.kind='attachment' and m.purged_at is null)))+p_bytes<900000000,'QUOTA_REACHED: new uploads are paused.');
 path:='avatar/'||aid::text||'.jpg';
 -- Null property_id prevents managers from seeing photo metadata in scoped snapshots.
 insert into public.attachments(id,owner_id,purpose,parent_id,object_path,bytes) values(aid,auth.uid(),'avatar',auth.uid(),path,p_bytes);
 return jsonb_build_object('id',aid,'path',path);
end $$;
revoke all on function public.reserve_attachment(text,uuid,integer) from public,anon;
grant execute on function public.reserve_attachment(text,uuid,integer) to authenticated;
notify pgrst,'reload schema';
