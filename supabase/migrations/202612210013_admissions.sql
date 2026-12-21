-- The catalogue is an explicit projection. Operational properties contain bank details.
create table public.hostel_listings (
 property_id uuid primary key references public.properties,
 published boolean not null default false, accepting boolean not null default true,
 rent bigint not null check(rent>0), deposit bigint not null check(deposit>=0),
 description text not null, rooms text not null, amenities text not null,
 rules text not null, photos text not null default '', map_url text not null default ''
);
create table public.applications (
 id uuid primary key default gen_random_uuid(), property_id uuid not null references public.properties,
 full_name text not null, phone text not null, email text not null,
 preferred_date date not null, room_type text not null, note text not null,
 status text not null check(status in ('waiting','offered','pending','approved','activated','rejected','withdrawn','expired')),
 submitted_by uuid references public.profiles, decided_by uuid references public.profiles,
 reason text not null default '', created_at timestamptz not null default clock_timestamp(),
 updated_at timestamptz not null default now(), deadline timestamptz,
 held_bed uuid unique references public.beds, response_token uuid default gen_random_uuid(),
 account_id uuid, booking_id uuid unique references public.bookings
);
create unique index application_email on public.applications(email)
 where status in ('waiting','offered','pending','approved');
create index waiting_order on public.applications(property_id,status,created_at,id);
create table public.admission_mail (
 id uuid primary key default gen_random_uuid(), application_id uuid not null references public.applications on delete cascade,
 kind text not null, attempts int not null default 0, retry_at timestamptz not null default now(),
 sent_at timestamptz, created_at timestamptz not null default now()
);
create index admission_delivery on public.admission_mail(application_id,kind,created_at desc);
create index admission_activation on public.applications(account_id) where account_id is not null;
create table public.application_limits (
 source text primary key, since timestamptz not null, hits int not null
);
do $$ declare t text; begin
 foreach t in array array['hostel_listings','applications','admission_mail','application_limits'] loop
  execute format('alter table public.%I enable row level security',t);
  execute format('revoke all on public.%I from public,anon,authenticated',t);
 end loop;
end $$;

create function public.free_beds(pid uuid) returns setof uuid language sql stable security definer set search_path=public,pg_temp as $$
 select b.id from public.beds b where b.property_id=pid and not b.blocked
 and not exists(select from public.stays s where s.bed_id=b.id and s.status in ('active','reserved'))
 and not exists(select from public.applications a where a.held_bed=b.id)
$$;
create function public.hostel_catalogue() returns jsonb language sql stable security definer set search_path=public,pg_temp as $$
 select coalesce(jsonb_agg(jsonb_build_object('property_id',p.id,'name',p.name,'locality',p.locality,
 'description',l.description,'rent',l.rent,'deposit',l.deposit,'rooms',l.rooms,'amenities',l.amenities,
 'photos',l.photos,'rules',l.rules,'map_url',l.map_url,'accepting',l.accepting,
 'available',(select count(*) from public.free_beds(p.id))) order by p.name),'[]')
 from public.hostel_listings l join public.properties p on p.id=l.property_id where l.published and p.active
$$;

-- Lock in property order within each queue. A hold is enforced on every stay write,
-- including staff moves and transfers that do not use the booking approval path.
create function public.offer_vacancies(pid uuid) returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare aid uuid; bid uuid;
begin
 perform 1 from public.properties where id=pid and active for update;
 if not found then return; end if;
 loop
  select id into aid from public.applications where property_id=pid and status='waiting' order by created_at,id limit 1 for update;
  exit when not found;
  select b.id into bid from public.beds b where b.id in (select public.free_beds(pid))
   order by b.id limit 1 for update skip locked;
  exit when not found;
  if not exists(select from public.free_beds(pid) f where f=bid) then continue; end if;
  update public.applications set status='offered',held_bed=bid,updated_at=now(),deadline=now()+interval '24 hours' where id=aid;
  insert into public.admission_mail(application_id,kind) values(aid,'offered');
 end loop;
end $$;

create function public.guard_vacancy() returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
declare a public.applications;
begin
 if tg_table_name='beds' then
  if new.blocked then
   perform public.require_true(not exists(select from public.applications where held_bed=new.id),'CONFLICT: bed held for the waiting list.');
  end if;
 elsif new.status in ('reserved','active') then
  perform 1 from public.beds where id=new.bed_id and not blocked for update;
  perform public.require_true(found,'CONFLICT: bed unavailable.');
  select * into a from public.applications where held_bed=new.bed_id or
   (booking_id=new.booking_id and held_bed is not null) order by (held_bed=new.bed_id) desc limit 1 for update;
  if found then
   perform public.require_true(a.booking_id=new.booking_id and a.held_bed=new.bed_id and a.status='activated'
    and a.account_id=new.resident_id,'CONFLICT: use the designated waiting-list bed.');
   update public.applications set held_bed=null where id=a.id;
  end if;
 end if;
 return new;
end $$;
create trigger protect_bed before update of blocked on public.beds for each row execute function public.guard_vacancy();
create trigger protect_stay before insert or update of status,bed_id on public.stays for each row execute function public.guard_vacancy();

create function public.release_vacancy() returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if tg_table_name='bookings' then
  update public.applications set held_bed=null where booking_id=new.id and held_bed is not null;
 end if;
 perform public.offer_vacancies(new.property_id);
 return new;
end $$;
create trigger new_vacancy after insert or update of blocked on public.beds for each row when (not new.blocked) execute function public.release_vacancy();
create trigger vacated_bed after update of status on public.stays for each row when (new.status in ('ended','expired','cancelled')) execute function public.release_vacancy();
create trigger cancelled_request after update of status on public.bookings for each row when (new.status in ('cancelled','rejected')) execute function public.release_vacancy();

-- Service-only entry point for anonymous submissions. Staff use the scoped wrapper below.
create function public.submit_application(p jsonb,actor uuid,source_key text) returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare pid uuid:=(p->>'property_id')::uuid; aid uuid:=(p->>'request_id')::uuid;
 email_key text:=lower(trim(p->>'email')); stage text; hits_now int; k text;
begin
 perform public.require_true(aid is not null and octet_length(p::text)<6000 and p->>'consent'='true'
  and length(trim(p->>'full_name')) between 2 and 120 and length(email_key)<=254
  and email_key ~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'
  and trim(p->>'phone') ~ '^[+]?[0-9 ()-]{7,24}$' and length(regexp_replace(p->>'phone','[^0-9]','','g')) between 7 and 15
  and (p->>'preferred_date')::date >= (now() at time zone 'Asia/Kolkata')::date,
  'VALIDATION: check contact details, arrival date and privacy acknowledgement.');
 if actor is null then
  foreach k in array array['network:'||md5(source_key),'email:'||md5(email_key)] loop
   insert into public.application_limits as lim values(k,now(),1) on conflict(source) do update set
    hits=case when lim.since<now()-interval '1 hour' then 1 else lim.hits+1 end,
    since=case when lim.since<now()-interval '1 hour' then now() else lim.since end returning hits into hits_now;
   if hits_now>(case when k like 'network:%' then 30 else 5 end) then return jsonb_build_object('error','Please wait before applying again.'); end if;
  end loop;
 end if;
 perform 1 from public.properties where id=pid and active for update;
 perform public.require_true(found and (actor is not null or exists(select from public.hostel_listings where property_id=pid and published and accepting)),
  'CONFLICT: applications are closed.');
 perform pg_advisory_xact_lock(hashtextextended(email_key,0));
 if exists(select from public.applications where id=aid and email=email_key and property_id=pid) then
  return jsonb_build_object('id',aid,'status',(select status from public.applications where id=aid));
 end if;
 if exists(select from public.profiles where lower(email)=email_key and status<>'deleted')
  or exists(select from public.applications where email=email_key and status in ('waiting','offered','pending','approved')) then
  return jsonb_build_object('error','Check your email for an existing request or sign in. Contact support if you need help.');
 end if;
 perform public.offer_vacancies(pid);
 stage:=case when exists(select from public.free_beds(pid)) then 'pending' else 'waiting' end;
 insert into public.applications(id,property_id,full_name,phone,email,preferred_date,room_type,note,status,submitted_by)
 values(aid,pid,trim(p->>'full_name'),trim(p->>'phone'),email_key,(p->>'preferred_date')::date,
  coalesce(p->>'room_type',''),coalesce(p->>'note',''),stage,actor);
 insert into public.admission_mail(application_id,kind) values(aid,stage);
 insert into public.audit_events(actor_id,action,record_id) values(actor,'admission.submitted',aid);
 if stage='pending' then perform public.notify_staff(pid,true,'New hostel application',aid); end if;
 return jsonb_build_object('id',aid,'status',stage);
end $$;

create function public.application_response(token uuid,confirm_interest boolean) returns text language plpgsql security definer set search_path=public,pg_temp as $$
declare a public.applications; pid uuid;
begin
 select property_id into pid from public.applications where response_token=token;
 perform 1 from public.properties where id=pid for update;
 select * into a from public.applications where response_token=token for update;
 perform public.require_true(found and a.status in ('waiting','offered','pending','approved') and confirm_interest is not null
  and (not confirm_interest or (a.status='offered' and a.deadline>now())),'CONFLICT: code expired or already used.');
 update public.applications set status=case when confirm_interest then 'pending' else 'withdrawn' end,
  updated_at=now(),deadline=null,held_bed=case when confirm_interest then held_bed end,response_token=gen_random_uuid() where id=a.id;
 insert into public.audit_events(action,record_id) values(case when confirm_interest then 'admission.confirmed' else 'admission.withdrawn' end,a.id);
 if confirm_interest then
  perform public.notify_staff(pid,true,'Waiting-list interest confirmed',a.id);
  insert into public.admission_mail(application_id,kind) values(a.id,'pending');
 else perform public.offer_vacancies(pid); end if;
 return case when confirm_interest then 'confirmed' else 'withdrawn' end;
end $$;

create function public.admission_action(op text,p jsonb) returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare pid uuid:=(p->>'property_id')::uuid; a public.applications; link text;
begin
 if op='refer' then
  perform public.require_true(public.is_staff(pid),'FORBIDDEN');
  return public.submit_application(p,auth.uid(),null);
 end if;
 perform public.require_true(public.is_admin(),'FORBIDDEN: administrator MFA required.');
 if op='listing' then
  perform public.require_true(octet_length(p::text)<16000 and length(trim(p->>'rooms'))>0 and length(trim(p->>'description'))>0,'VALIDATION: add room types and a description.');
  foreach link in array string_to_array(concat_ws(E'\n',p->>'map_url',p->>'photos'),E'\n') loop
   perform public.require_true(trim(link)='' or trim(link) ~ '^https://[^[:space:]]+$','VALIDATION: enter one HTTPS link per line.');
  end loop;
  insert into public.hostel_listings values(pid,(p->>'published')::boolean,(p->>'accepting')::boolean,
   (p->>'rent')::bigint,(p->>'deposit')::bigint,p->>'description',p->>'rooms',p->>'amenities',
   p->>'rules',p->>'photos',p->>'map_url')
  on conflict(property_id) do update set published=excluded.published,accepting=excluded.accepting,
   rent=excluded.rent,deposit=excluded.deposit,description=excluded.description,rooms=excluded.rooms,
   amenities=excluded.amenities,rules=excluded.rules,photos=excluded.photos,map_url=excluded.map_url;
 else
  perform 1 from public.properties where id=pid and active for update;
  perform public.require_true(found,'CONFLICT: inactive property.');
  select * into a from public.applications where id=(p->>'id')::uuid and property_id=pid for update;
  perform public.require_true(found,'CONFLICT: refresh applications.');
  if op='approve' and a.status='pending' then
   perform public.require_true(not exists(select from public.profiles where lower(email)=a.email and status<>'deleted'),'CONFLICT: existing account.');
   update public.applications set status='approved',decided_by=auth.uid(),updated_at=now(),
    deadline=case when held_bed is not null then now()+interval '48 hours' end where id=a.id;
   insert into public.admission_mail(application_id,kind) values(a.id,'approved');
   perform public.notify_staff(pid,false,'New approved applicant',a.id);
  elsif op='reject' and a.status in ('pending','approved') then
   perform public.require_true(length(trim(p->>'reason')) between 3 and 500,'VALIDATION: enter a reason.');
   update public.applications set status='rejected',reason=trim(p->>'reason'),decided_by=auth.uid(),
    updated_at=now(),held_bed=null,deadline=null where id=a.id;
   insert into public.admission_mail(application_id,kind) values(a.id,'rejected');
   perform public.offer_vacancies(pid);
  elsif op='resend' and a.status in ('approved','offered','pending','waiting','rejected') and (a.deadline is null or a.deadline>now()) then
   perform public.require_true(not exists(select from public.admission_mail where application_id=a.id and kind=a.status
    and ((sent_at is null and attempts<5) or created_at>now()-interval '1 minute')),'CONFLICT: email already queued or recently sent.');
   insert into public.admission_mail(application_id,kind) values(a.id,a.status);
  else raise exception 'CONFLICT: application changed. Refresh and retry.'; end if;
 end if;
 insert into public.audit_events(actor_id,action,record_id) values(auth.uid(),'admission.'||op,coalesce(a.id,pid));
 return jsonb_build_object('ok',true);
end $$;

create function public.admission_desk() returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
begin
 perform public.require_true(public.app_role() in ('admin','manager'),'FORBIDDEN');
 return jsonb_build_object(
 'listings',case when public.is_admin() then (select jsonb_agg(l) from public.hostel_listings l) end,
 'holds',(select jsonb_agg(jsonb_build_object('id',held_bed,'booking_id',booking_id)) from public.applications where held_bed is not null and public.is_staff(property_id)),
 'applications',(select jsonb_agg(to_jsonb(a)-'response_token'||jsonb_build_object(
  'booking_status',b.status,'position',case when a.status='waiting' then queue.pos end,
  'delivery',case when public.is_admin() then (select case when sent_at is not null then 'sent' when attempts>=5 then 'failed' else 'queued' end
   from public.admission_mail where application_id=a.id and kind=a.status order by created_at desc limit 1) end
  ) order by a.created_at,a.id)
  from public.applications a left join public.bookings b on a.booking_id=b.id
  left join (select id,row_number() over(partition by property_id order by created_at,id) pos from public.applications where status='waiting') queue on queue.id=a.id
  where public.is_admin() or (public.is_staff(a.property_id) and a.status in ('approved','activated') and b.status is distinct from 'checked_in'
    and (a.account_id is null or not exists(select from public.profiles where id=a.account_id and property_id is distinct from a.property_id)))));
end $$;

-- Only a verified password change on the exact invited Auth identity can activate
-- admission. No client-editable role, email metadata or property is trusted.
create function public.activate_admission() returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
declare a public.applications; booking uuid;
begin
 if new.email_confirmed_at is null or coalesce(to_jsonb(new)->>'encrypted_password','')=''
  or (to_jsonb(old)->>'encrypted_password') is not distinct from (to_jsonb(new)->>'encrypted_password') then return new; end if;
 select * into a from public.applications where account_id=new.id and status='approved'
  and email=lower(to_jsonb(new)->>'email') and (deadline is null or deadline>now()) for update;
 if not found then return new; end if;
 insert into public.profiles(id,full_name,email,role,property_id,phone)
  values(new.id,a.full_name,a.email,'resident',a.property_id,a.phone);
 insert into public.bookings(resident_id,property_id,preferred_date,note)
  values(new.id,a.property_id,a.preferred_date,concat_ws(' · ',nullif(a.room_type,''),nullif(a.note,''))) returning id into booking;
 update public.applications set status='activated',updated_at=now(),booking_id=booking,deadline=null,response_token=null where id=a.id;
 perform public.notify_staff(a.property_id,false,'Bed request ready',booking);
 insert into public.audit_events(actor_id,action,record_id) values(new.id,'admission.activated',a.id);
 return new;
end $$;
create trigger falimees_activate after update on auth.users for each row execute function public.activate_admission();

-- Do not leave an application copy of erased contact details or an orphan hold.
create function public.erase_admission() returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
begin
 update public.bookings set status='cancelled',note='' where resident_id=new.id and status='submitted';
 update public.bookings set note='' where resident_id=new.id and id in (select booking_id from public.applications where account_id=new.id);
 delete from public.applications where account_id=new.id or email=lower(old.email);
 return new;
end $$;
create trigger erase_applicant after update of status on public.profiles for each row
 when (new.status='deleted' and old.status<>'deleted') execute function public.erase_admission();

create function public.process_admissions() returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare pid uuid; batch jsonb; days int;
begin
 for pid in select distinct property_id from public.applications where status='waiting' or deadline<=now() order by 1 loop
  perform 1 from public.properties where id=pid for update;
  update public.applications set held_bed=null,deadline=null,status='expired',updated_at=now()
   where property_id=pid and deadline<=now() and status in ('approved','offered');
  perform public.offer_vacancies(pid);
 end loop;
 delete from public.application_limits where since<now()-interval '1 hour';
 select (value->>'applicant_days')::int into days from public.app_settings where key='retention_policy' and (value->>'approved')::boolean;
 if days>0 then
  delete from public.applications a where status in ('expired','rejected','withdrawn','activated') and held_bed is null
   and updated_at<now()-make_interval(days=>days)
   and not exists(select from public.retention_holds where subject_id=a.account_id and until_date>=current_date)
   and not exists(select from public.bookings where id=a.booking_id and status in ('submitted','reserved'));
 end if;
 with picked as (
  select m.id from public.admission_mail m join public.applications a on a.id=m.application_id and m.kind=a.status
   where m.sent_at is null and m.retry_at<=now() and m.attempts<5 order by m.created_at limit 8 for update of m skip locked
 ), claimed as (
  update public.admission_mail m set attempts=attempts+1,retry_at=now()+interval '10 minutes' where id in (select id from picked) returning *
 ), timed as (
  -- Grant the full window from the delivery attempt, including worker delays.
  -- An intentional resend of a previously delivered offer never extends it.
  update public.applications a set deadline=now()+case when c.kind='offered' then interval '24 hours' else interval '48 hours' end
   from claimed c where a.id=c.application_id and a.status=c.kind and a.deadline is not null
   and not exists(select from public.admission_mail prior where prior.application_id=a.id and prior.kind=c.kind and prior.sent_at is not null)
   returning a.id,a.deadline
 )
 select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'kind',c.kind,'application_id',a.id,'email',a.email,
 'account_id',a.account_id,'token',a.response_token,'reason',a.reason,'hostel',h.name,'deadline',coalesce(t.deadline,a.deadline),
 'confirmed',u.email_confirmed_at is not null)),'[]') into batch
 from claimed c join public.applications a on a.id=c.application_id join public.properties h on h.id=a.property_id
 left join timed t on t.id=a.id
 left join auth.users u on u.id=coalesce(a.account_id,(
   select prev.account_id from public.applications prev where prev.email=a.email and prev.status in ('expired','withdrawn','rejected')
    and prev.account_id is not null order by prev.updated_at desc limit 1));
 return batch;
end $$;
create function public.bind_invitation(aid uuid,uid uuid) returns boolean language plpgsql security definer set search_path=public,pg_temp as $$
begin
 update public.applications a set account_id=uid where id=aid and status='approved'
  and (account_id is null or account_id=uid) and (deadline is null or deadline>now())
  and exists(select from auth.users u where u.id=uid and lower(to_jsonb(u)->>'email')=a.email)
  and not exists(select from public.profiles where id=uid);
 return found;
end $$;

do $$ declare fn regprocedure; begin
 for fn in select oid::regprocedure from pg_proc where pronamespace='public'::regnamespace and proname in
 ('hostel_catalogue','free_beds','offer_vacancies','guard_vacancy','release_vacancy','submit_application',
  'application_response','admission_action','admission_desk','activate_admission','erase_admission','process_admissions','bind_invitation') loop
  execute format('revoke all on function %s from public,anon,authenticated',fn);
 end loop;
end $$;
grant execute on function public.hostel_catalogue(),public.application_response(uuid,boolean) to anon,authenticated;
grant execute on function public.admission_desk(),public.admission_action(text,jsonb) to authenticated;
grant execute on function public.submit_application(jsonb,uuid,text),public.process_admissions(),public.bind_invitation(uuid,uuid) to service_role;
grant select,update on public.admission_mail to service_role;
