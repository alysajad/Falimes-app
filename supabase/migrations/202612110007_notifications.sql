create table public.notification_dedup (event_key text primary key, created_at timestamptz not null default now());
alter table public.notification_dedup enable row level security;
revoke all on public.notification_dedup from public,anon,authenticated;
grant all on public.notification_dedup to service_role;
create function public.emit_once(p_user uuid,p_title text,p_body text,p_target uuid,p_key text) returns void language plpgsql security definer set search_path=public,pg_temp as $$
begin
 insert into public.notification_dedup(event_key) values(p_key||':'||p_user::text) on conflict do nothing;
 if found then perform public.emit_event(p_user,p_title,p_body,p_target); end if;
end $$;
create function public.notify_staff(p_property uuid,p_private boolean,p_title text,p_target uuid) returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare person public.profiles; begin
 for person in select * from public.profiles p where status='active' and (role='admin' or (not p_private and role='manager' and exists(select 1 from public.manager_properties a where a.user_id=p.id and a.property_id=p_property))) loop
  perform public.emit_once(person.id,p_title,'Open your approval desk to view the update.',p_target,'staff:'||p_target::text);
 end loop;
end $$;
create function public.run_due_reminders() returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare c public.charges; today date:=(now() at time zone 'Asia/Kolkata')::date; begin
 for c in select * from public.charges where due_on<today and mod(today-due_on,7)=0 and public.charge_balance(id)>0 loop
  if exists(select 1 from public.profiles where id=c.resident_id and status='active') then
   perform public.emit_once(c.resident_id,'Rent reminder','You have an outstanding charge. Open Payments to view it.',c.id,'overdue:'||c.id::text||':'||today::text);
  end if;
 end loop;
end $$;
create function public.publish_notice(p_record uuid) returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare r public.records; p public.profiles; begin
 select * into r from public.records where id=p_record and kind='content' and status='published';
 if r.id is null then return; end if;
 for p in select * from public.profiles where status='active' and role='resident' and (r.property_id is null or property_id=r.property_id) loop
  perform public.emit_once(p.id,'Noticeboard update','A new hostel notice is available.',r.id,'notice:'||r.id::text);
 end loop;
end $$;
revoke execute on function public.emit_once(uuid,text,text,uuid,text),public.notify_staff(uuid,boolean,text,uuid),public.run_due_reminders(),public.publish_notice(uuid) from public,anon,authenticated;
