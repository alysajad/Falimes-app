-- GENERATED first-install bundle. Prefer CLI migrations for tracked deployments.
BEGIN;

-- Migration: 202612110001_schema.sql
-- Falimees V1. Business writes are made through app_command, not table grants.
create table public.properties (
  id uuid primary key default gen_random_uuid(), name text not null check(length(name) between 2 and 100),
  locality text not null default '', phone text not null default '', upi_id text not null default '',
  payee text not null default '', active boolean not null default true, created_at timestamptz not null default now()
);
create table public.profiles (
  id uuid primary key, full_name text not null default '', email text not null,
  role text not null check(role in ('resident','manager','admin')), status text not null default 'active' check(status in ('active','suspended','deleted')),
  property_id uuid references public.properties, phone text not null default '', address text not null default '',
  birth_date date, verified_birth_date date, emergency_contact text not null default '',
  guardian_name text not null default '', guardian_phone text not null default '', guardian_verified boolean not null default false,
  guardian_consent text not null default '', identity_status text not null default 'pending' check(identity_status in ('pending','verified','rejected')),
  monthly_rent bigint not null default 0 check(monthly_rent>=0), next_rent bigint check(next_rent>=0), next_rent_effective date, deposit_required bigint not null default 0 check(deposit_required>=0),
  billing_anchor date, billing_end date, created_at timestamptz not null default now()
);
create table public.manager_properties (
  user_id uuid not null references public.profiles, property_id uuid not null references public.properties,
  primary key(user_id,property_id)
);
create table public.beds (
  id uuid primary key default gen_random_uuid(), property_id uuid not null references public.properties,
  room text not null, label text not null, blocked boolean not null default false,
  unique(property_id,room,label)
);
create table public.bookings (
  id uuid primary key default gen_random_uuid(), resident_id uuid not null references public.profiles,
  property_id uuid not null references public.properties, preferred_date date not null,
  note text not null default '', status text not null default 'submitted' check(status in ('submitted','reserved','checked_in','cancelled','expired','rejected')),
  decision_note text not null default '', created_at timestamptz not null default now()
);
create unique index one_open_booking on public.bookings(resident_id) where status in ('submitted','reserved');
create table public.stays (
  id uuid primary key default gen_random_uuid(), booking_id uuid references public.bookings,
  resident_id uuid not null references public.profiles, property_id uuid not null references public.properties,
  bed_id uuid not null references public.beds, status text not null check(status in ('reserved','active','ended','cancelled','expired')),
  expires_at timestamptz, started_at timestamptz, ended_at timestamptz, created_at timestamptz not null default now()
);
create unique index one_bed_allocation on public.stays(bed_id) where status in ('reserved','active');
create unique index one_resident_allocation on public.stays(resident_id) where status in ('reserved','active');
create table public.charges (
  id uuid primary key default gen_random_uuid(), resident_id uuid not null references public.profiles,
  property_id uuid not null references public.properties, kind text not null check(kind in ('rent','deposit','fee','opening_rent','opening_deposit')),
  label text not null, amount bigint not null check(amount>0), due_on date not null,
  period_start date, created_at timestamptz not null default now(),
  unique(resident_id,kind,period_start)
);
create table public.payments (
  id uuid primary key default gen_random_uuid(), resident_id uuid not null references public.profiles,
  property_id uuid not null references public.properties, amount bigint not null check(amount>0),
  reference text not null, recipient text not null, paid_on date not null, payer text not null,
  intended_charge uuid not null references public.charges,
  status text not null default 'submitted' check(status in ('submitted','under_review','needs_correction','awaiting_admin','verified','rejected','withdrawn','reversed')),
  note text not null default '', reviewed_by uuid references public.profiles, verified_by uuid references public.profiles,
  verified_at timestamptz, created_at timestamptz not null default now(),
  unique(recipient,reference)
);
create table public.payment_allocations (
  payment_id uuid not null references public.payments, charge_id uuid not null references public.charges,
  amount bigint not null check(amount>0), primary key(payment_id,charge_id)
);
create table public.adjustments (
  id uuid primary key default gen_random_uuid(), resident_id uuid not null references public.profiles,
  property_id uuid not null references public.properties, charge_id uuid references public.charges,
  kind text not null check(kind in ('credit','refund','deposit_deduction','opening_deposit')),
  amount bigint not null check(amount>0), reason text not null check(length(trim(reason))>=3),
  reference text, actor_id uuid not null references public.profiles, created_at timestamptz not null default now()
);
create unique index unique_refund_reference on public.adjustments(property_id,reference) where kind='refund';
create table public.records (
  id uuid primary key default gen_random_uuid(), kind text not null check(kind in ('ticket','task','maintenance','leave','guest','rating','feedback','fingerprint','content','deletion','transfer')),
  property_id uuid references public.properties, resident_id uuid references public.profiles,
  title text not null check(length(title) between 1 and 200), status text not null,
  details jsonb not null default '{}', admin_only boolean not null default false,
  period_key date, version integer not null default 1,
  created_by uuid not null references public.profiles, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create unique index weekly_rating on public.records(resident_id,period_key) where kind='rating';
create index record_scope on public.records(property_id,kind,created_at desc);
create table public.messages (
  id uuid primary key default gen_random_uuid(), record_id uuid not null references public.records,
  author_id uuid not null references public.profiles, body text not null check(length(trim(body)) between 1 and 4000),
  created_at timestamptz not null default now()
);
create table public.machines (
  id uuid primary key default gen_random_uuid(), property_id uuid not null references public.properties,
  name text not null, active boolean not null default true, start_hour integer not null default 7 check(start_hour between 0 and 22),
  end_hour integer not null default 22 check(end_hour between 1 and 24 and end_hour>start_hour)
);
create table public.laundry_slots (
  id uuid primary key default gen_random_uuid(), machine_id uuid not null references public.machines,
  property_id uuid not null references public.properties, starts_at timestamptz not null, ends_at timestamptz not null check(ends_at>starts_at),
  blocked boolean not null default false, unique(machine_id,starts_at)
);
create table public.laundry_reservations (
  id uuid primary key default gen_random_uuid(), slot_id uuid not null references public.laundry_slots,
  resident_id uuid not null references public.profiles, property_id uuid not null references public.properties,
  local_day date not null, status text not null default 'reserved' check(status in ('reserved','cancelled','elapsed')),
  note text not null default '', created_at timestamptz not null default now()
);
create unique index one_slot_booking on public.laundry_reservations(slot_id) where status='reserved';
create unique index one_booking_per_day on public.laundry_reservations(resident_id,local_day) where status='reserved';
create table public.expenses (
  id uuid primary key default gen_random_uuid(), property_id uuid not null references public.properties,
  kind text not null check(kind in ('expense','salary')), title text not null, category text not null,
  amount bigint not null check(amount>0), incurred_on date not null, payee text not null default '',
  status text not null default 'submitted' check(status in ('submitted','approved','rejected')),
  note text not null default '', created_by uuid not null references public.profiles, created_at timestamptz not null default now()
);
create table public.disbursements (
  id uuid primary key default gen_random_uuid(), expense_id uuid not null references public.expenses,
  amount bigint not null check(amount>0), reference text not null, paid_on date not null,
  status text not null default 'submitted' check(status in ('submitted','verified','rejected','reversed')),
  created_by uuid not null references public.profiles, verified_by uuid references public.profiles,
  created_at timestamptz not null default now(), unique(expense_id,reference)
);
create table public.notifications (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles,
  title text not null, body text not null, record_id uuid, read_at timestamptz, created_at timestamptz not null default now()
);
create table public.audit_events (
  id bigint generated always as identity primary key, actor_id uuid references public.profiles,
  action text not null, record_id uuid, details jsonb not null default '{}', created_at timestamptz not null default now()
);
create table public.command_results (
  actor_id uuid not null, request_id uuid not null, action text not null, payload jsonb not null,
  result jsonb not null, created_at timestamptz not null default now(), primary key(actor_id,request_id)
);
create table public.attachments (
  id uuid primary key default gen_random_uuid(), owner_id uuid not null references public.profiles,
  property_id uuid references public.properties, purpose text not null check(purpose in ('identity','payment','record','expense')),
  parent_id uuid not null, object_path text not null unique, bytes integer not null check(bytes>0 and bytes<=250000),
  status text not null default 'reserved' check(status in ('reserved','complete','deleted')), expires_at timestamptz not null default now()+interval '1 hour',
  created_at timestamptz not null default now()
);
create table public.device_tokens (
  user_id uuid not null references public.profiles, token text not null unique, created_at timestamptz not null default now(), primary key(user_id,token)
);
create table public.delivery_outbox (
  id uuid primary key default gen_random_uuid(), notification_id uuid not null unique references public.notifications,
  attempts integer not null default 0, available_at timestamptz not null default now(), delivered_at timestamptz,
  last_error text
);
create table public.app_settings (key text primary key, value jsonb not null);
insert into public.app_settings values ('storage_limit_bytes','900000000'),('retention_policy','{"approved":false}');

create function public.app_role() returns text language sql stable security definer set search_path=public,pg_temp as $$
 select case when p.role='admin' and coalesce(auth.jwt()->>'aal','aal1')<>'aal2' then 'admin_pending' else p.role end
 from public.profiles p join auth.users a on a.id=p.id
 where p.id=auth.uid() and p.status='active' and a.email_confirmed_at is not null
$$;
create function public.is_admin() returns boolean language sql stable security definer set search_path=public,pg_temp as $$
 select coalesce(public.app_role()='admin',false)
$$;
create function public.is_staff(pid uuid) returns boolean language sql stable security definer set search_path=public,pg_temp as $$
 select public.is_admin() or (public.app_role()='manager' and exists(select 1 from public.manager_properties where user_id=auth.uid() and property_id=pid))
$$;
create function public.can_property(pid uuid) returns boolean language sql stable security definer set search_path=public,pg_temp as $$
 select public.is_staff(pid) or (public.app_role()='resident' and exists(select 1 from public.profiles where id=auth.uid() and property_id=pid))
$$;
create function public.can_resident(rid uuid,pid uuid) returns boolean language sql stable security definer set search_path=public,pg_temp as $$
 select public.is_staff(pid) or (public.app_role()='resident' and rid=auth.uid())
$$;
create function public.can_record(r public.records) returns boolean language sql stable security definer set search_path=public,pg_temp as $$
 select public.is_admin() or
 (public.app_role()='manager' and public.is_staff(r.property_id) and not r.admin_only and r.kind not in ('rating','deletion')) or
 (public.app_role()='resident' and ((r.resident_id=auth.uid() and r.kind not in ('feedback')) or
 (r.kind='content' and r.status='published' and (r.property_id is null or public.can_property(r.property_id)))))
$$;

do $$ declare t text; begin
 foreach t in array array['properties','profiles','manager_properties','beds','bookings','stays','charges','payments','payment_allocations','adjustments','records','messages','machines','laundry_slots','laundry_reservations','expenses','disbursements','notifications','audit_events','command_results','attachments','device_tokens','delivery_outbox','app_settings'] loop
 execute format('alter table public.%I enable row level security',t);
 execute format('revoke all on public.%I from anon, authenticated',t);
 execute format('grant select on public.%I to authenticated',t);
 end loop;
end $$;
create policy property_read on public.properties for select to authenticated using(public.can_property(id));
-- Profiles contain guardian data: no resident directory and no manager history bypass.
create policy profile_read on public.profiles for select to authenticated using(
 (id=auth.uid() and status='active') or public.is_admin() or (role='resident' and public.is_staff(property_id))
);
create policy assignment_read on public.manager_properties for select to authenticated using(user_id=auth.uid() and public.app_role()='manager' or public.is_admin());
create policy bed_read on public.beds for select to authenticated using(public.can_property(property_id));
create policy booking_read on public.bookings for select to authenticated using(public.can_resident(resident_id,property_id));
create policy stay_read on public.stays for select to authenticated using(public.can_resident(resident_id,property_id));
create policy charge_read on public.charges for select to authenticated using(public.can_resident(resident_id,property_id));
create policy payment_read on public.payments for select to authenticated using(public.can_resident(resident_id,property_id));
create policy allocation_read on public.payment_allocations for select to authenticated using(exists(select 1 from public.payments p where p.id=payment_id and public.can_resident(p.resident_id,p.property_id)));
create policy adjustment_read on public.adjustments for select to authenticated using(public.can_resident(resident_id,property_id));
create policy record_read on public.records for select to authenticated using(public.can_record(records));
create policy message_read on public.messages for select to authenticated using(exists(select 1 from public.records r where r.id=record_id and public.can_record(r)));
create policy machine_read on public.machines for select to authenticated using(public.can_property(property_id));
create policy slot_read on public.laundry_slots for select to authenticated using(public.can_property(property_id));
create policy reservation_read on public.laundry_reservations for select to authenticated using(public.can_resident(resident_id,property_id));
create policy expense_read on public.expenses for select to authenticated using(public.is_admin() or (kind='expense' and public.is_staff(property_id)));
create policy disbursement_read on public.disbursements for select to authenticated using(exists(select 1 from public.expenses e where e.id=expense_id and (public.is_admin() or(e.kind='expense' and public.is_staff(e.property_id)))));
create policy notification_read on public.notifications for select to authenticated using(user_id=auth.uid() and public.app_role() in ('resident','manager','admin'));
create policy audit_read on public.audit_events for select to authenticated using(public.is_admin());
-- Private file metadata is fetched by an authorized endpoint; no public table policy.

create function public.charge_balance(cid uuid) returns bigint language sql stable security definer set search_path=public,pg_temp as $$
 select c.amount - coalesce((select sum(a.amount) from public.payment_allocations a join public.payments p on p.id=a.payment_id where a.charge_id=c.id and p.status='verified'),0)
 -coalesce((select sum(amount) from public.adjustments where charge_id=c.id and kind='credit'),0)
 from public.charges c where c.id=cid
$$;
create function public.deposit_balance(rid uuid,pid uuid) returns bigint language sql stable security definer set search_path=public,pg_temp as $$
 select coalesce((select sum(a.amount) from public.payment_allocations a join public.payments p on p.id=a.payment_id join public.charges c on c.id=a.charge_id where p.status='verified' and c.kind='deposit' and c.resident_id=rid and c.property_id=pid),0)
 +coalesce((select sum(case when kind='opening_deposit' then amount else -amount end) from public.adjustments where resident_id=rid and property_id=pid and kind in ('opening_deposit','refund','deposit_deduction')),0)
$$;
create function public.emit_event(rid uuid, title text, body text, target uuid default null) returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare nid uuid; begin
 if rid is null then return; end if;
 insert into public.notifications(user_id,title,body,record_id) values(rid,title,body,target) returning id into nid;
 insert into public.delivery_outbox(notification_id) values(nid);
end $$;
create function public.require_true(ok boolean, message text) returns void language plpgsql as $$
begin if not coalesce(ok,false) then raise exception '%',message using errcode='P0001'; end if; end $$;
create function public.billing_day(anchor date, month_start date) returns date language sql immutable as $$
 select (date_trunc('month',month_start)::date + (least(extract(day from anchor)::int,extract(day from (date_trunc('month',month_start)+interval '1 month - 1 day'))::int)-1))::date
$$;
create function public.run_daily_jobs() returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare p public.profiles; d date; due date; n int:=0; today date := (now() at time zone 'Asia/Kolkata')::date;
begin
 for p in select * from public.profiles where billing_anchor is not null and role='resident' and monthly_rent>0 for update loop
  for d in select generate_series(date_trunc('month',p.billing_anchor),date_trunc('month',today),interval '1 month')::date loop
   due:=public.billing_day(p.billing_anchor,d);
   if due<=today and due>=p.billing_anchor and (p.billing_end is null or due<p.billing_end) then
    if p.next_rent is not null and due>=p.next_rent_effective and not exists(select 1 from public.charges where resident_id=p.id and kind='rent' and period_start=due) then
     update public.profiles set monthly_rent=next_rent,next_rent=null,next_rent_effective=null where id=p.id returning * into p;
    end if;
    insert into public.charges(resident_id,property_id,kind,label,amount,due_on,period_start)
     values(p.id,p.property_id,'rent','Monthly rent · '||to_char(due,'Mon YYYY'),p.monthly_rent,due,due) on conflict do nothing;
    if found then n:=n+1; perform public.emit_event(p.id,'Rent is due','Your monthly charge is ready to view.'); end if;
   end if;
  end loop;
 end loop;
 update public.bookings set status='expired' where id in(select booking_id from public.stays where status='reserved' and expires_at<now());
 update public.stays set status='expired' where status='reserved' and expires_at<now();
 update public.laundry_reservations r set status='elapsed' from public.laundry_slots s where s.id=r.slot_id and r.status='reserved' and s.ends_at<=now();
 insert into public.laundry_slots(machine_id,property_id,starts_at,ends_at)
 select m.id,m.property_id,((today+day)::timestamp+make_interval(hours=>hour)) at time zone 'Asia/Kolkata',((today+day)::timestamp+make_interval(hours=>hour+1)) at time zone 'Asia/Kolkata'
 from public.machines m cross join generate_series(0,6) day cross join generate_series(0,23) hour
 where m.active and hour>=m.start_hour and hour<m.end_hour on conflict do nothing;
 perform public.run_recurring_tasks();
 perform public.run_due_reminders();
 return jsonb_build_object('charges_created',n);
end $$;

-- Only explicitly granted API entry points are executable by clients.
revoke execute on all functions in schema public from public,anon,authenticated;
grant execute on function public.app_role(),public.is_admin(),public.is_staff(uuid),public.can_property(uuid),public.can_resident(uuid,uuid),public.can_record(public.records) to authenticated;


-- Migration: 202612110002_commands.sql
create function public.session_profile() returns jsonb language sql stable security definer set search_path=public,pg_temp as $$
 select jsonb_build_object('id',id,'full_name',full_name,'role',role,'status',status,'email',email,'assurance',coalesce(auth.jwt()->>'aal','aal1'))
 from public.profiles where id=auth.uid()
$$;

create function public.app_command(p_action text,p_payload jsonb,p_request_id uuid) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
#variable_conflict use_variable
declare
 uid uuid:=auth.uid(); role_name text:=public.app_role(); pid uuid; rid uuid; cid uuid; result_id uuid; bid uuid;
 n bigint; total bigint; credit bigint; item jsonb; old_result public.command_results;
 person public.profiles; booking public.bookings; stay public.stays; bed public.beds;
 payment public.payments; charge public.charges; rec public.records; slot public.laundry_slots;
 reservation public.laundry_reservations; expense public.expenses; disb public.disbursements;
 kind text; next_status text; note text:=trim(coalesce(p_payload->>'note','')); details jsonb;
 local_today date:=(now() at time zone 'Asia/Kolkata')::date; result jsonb;
begin
 perform public.require_true(uid is not null and role_name in ('resident','manager','admin'),'FORBIDDEN: verified active account and required MFA needed.');
 perform public.require_true(p_request_id is not null,'VALIDATION: request ID required.');
 perform public.require_true(octet_length(p_payload::text)<=24000,'VALIDATION: request is too large.');
 perform pg_advisory_xact_lock(hashtextextended(uid::text||p_request_id::text,0));
 select * into old_result from public.command_results where actor_id=uid and request_id=p_request_id;
 if found then
  perform public.require_true(old_result.action=p_action and old_result.payload=p_payload,'CONFLICT: request ID already used.'); return old_result.result;
 end if;
 perform public.require_true((select count(*) from public.command_results where actor_id=uid and created_at>now()-interval '1 minute')<90,'VALIDATION: please wait a minute before submitting more requests.');
 pid:=nullif(p_payload->>'property_id','')::uuid; rid:=nullif(p_payload->>'resident_id','')::uuid;
 cid:=nullif(p_payload->>'id','')::uuid; n:=coalesce(nullif(p_payload->>'amount','')::bigint,0);
 if p_action='profile.update' then
  select * into person from public.profiles where id=uid for update;
  perform public.require_true(role_name='resident','FORBIDDEN');
  perform public.require_true(length(trim(p_payload->>'full_name'))>=2,'VALIDATION: enter your full name.');
  perform public.require_true(person.verified_birth_date is null or person.verified_birth_date=(p_payload->>'birth_date')::date,'FORBIDDEN: ask an administrator to correct a verified birth date.');
  perform public.require_true((p_payload->>'birth_date')::date<local_today,'VALIDATION: invalid birth date.');
  update public.profiles set full_name=trim(p_payload->>'full_name'),phone=p_payload->>'phone',address=p_payload->>'address',
   birth_date=(p_payload->>'birth_date')::date,emergency_contact=p_payload->>'emergency_contact',
   guardian_verified=case when guardian_name=coalesce(p_payload->>'guardian_name','') and guardian_phone=coalesce(p_payload->>'guardian_phone','') then guardian_verified else false end,
   guardian_name=coalesce(p_payload->>'guardian_name',''),guardian_phone=coalesce(p_payload->>'guardian_phone','') where id=uid;
  result_id:=uid;
 elsif p_action='profile.verify_guardian' then
  select * into person from public.profiles where id=cid for update;
  perform public.require_true(public.is_staff(person.property_id) and length(person.guardian_phone)>=6 and length(note)>=3,'VALIDATION: guardian contact and confirmation reference required.');
  update public.profiles set guardian_verified=true,guardian_consent=note where id=cid; result_id:=cid;
 elsif p_action='profile.verify_identity' then
  perform public.require_true(public.is_admin(),'FORBIDDEN');
  select * into person from public.profiles where id=cid for update;
  next_status:=p_payload->>'status';
  perform public.require_true(next_status in ('verified','rejected') and person.birth_date is not null,'VALIDATION: profile birth date and decision required.');
  perform public.require_true(next_status='rejected' or exists(select 1 from public.attachments where owner_id=cid and purpose='identity' and status='complete'),'VALIDATION: review the uploaded identity documents first.');
  update public.profiles set identity_status=next_status,verified_birth_date=case when next_status='verified' then birth_date else verified_birth_date end where id=cid;
  perform public.emit_event(cid,'Identity review updated',coalesce(nullif(note,''),'View your profile for the result.')); result_id:=cid;
 elsif p_action='profile.rent' then
  perform public.require_true(public.is_admin() and n>0,'FORBIDDEN: administrator and a positive rent required.');
  select * into person from public.profiles where id=cid for update;
  update public.profiles set monthly_rent=case when billing_anchor is null then n else monthly_rent end,
   next_rent=case when billing_anchor is not null then n else null end,
   next_rent_effective=case when billing_anchor is not null then case when public.billing_day(billing_anchor,local_today)>local_today then public.billing_day(billing_anchor,local_today) else public.billing_day(billing_anchor,(date_trunc('month',local_today)+interval '1 month')::date) end end,deposit_required=coalesce((p_payload->>'deposit')::bigint,0) where id=cid; result_id:=cid;
 elsif p_action='profile.access' then
  perform public.require_true(public.is_admin() and p_payload->>'status' in ('active','suspended'),'FORBIDDEN');
  perform pg_advisory_xact_lock(7123301);
  select * into person from public.profiles where id=cid for update;
  perform public.require_true(not(person.role='admin' and p_payload->>'status'='suspended' and (select count(*) from public.profiles where role='admin' and status='active')<=1),'CONFLICT: retain an active administrator.');
  update public.profiles set status=p_payload->>'status' where id=cid; result_id:=cid;
 elsif p_action='manager.assign' then
  perform public.require_true(public.is_admin() and exists(select 1 from public.profiles where id=cid and role='manager'),'FORBIDDEN');
  if coalesce((p_payload->>'remove')::boolean,false) then delete from public.manager_properties where user_id=cid and property_id=pid;
  else insert into public.manager_properties values(cid,pid) on conflict do nothing; end if; result_id:=cid;
 elsif p_action='property.save' then
  perform public.require_true(public.is_admin(),'FORBIDDEN');
  if cid is null then
   insert into public.properties(name,locality,phone,upi_id,payee) values(trim(p_payload->>'name'),coalesce(p_payload->>'locality',''),coalesce(p_payload->>'phone',''),coalesce(p_payload->>'upi_id',''),coalesce(p_payload->>'payee','')) returning id into result_id;
  else
   update public.properties set name=trim(p_payload->>'name'),locality=coalesce(p_payload->>'locality',''),phone=coalesce(p_payload->>'phone',''),upi_id=coalesce(p_payload->>'upi_id',''),payee=coalesce(p_payload->>'payee','') where id=cid returning id into result_id;
  end if;
 elsif p_action='bed.create' then
  perform public.require_true(public.is_admin(),'FORBIDDEN');
  insert into public.beds(property_id,room,label) values(pid,trim(p_payload->>'room'),trim(p_payload->>'label')) returning id into result_id;
 elsif p_action='bed.block' then
  select * into bed from public.beds where id=cid for update;
  perform public.require_true(public.is_staff(bed.property_id),'FORBIDDEN');
  perform public.require_true(not exists(select 1 from public.stays where bed_id=cid and status in ('active','reserved')),'CONFLICT: bed is allocated.');
  update public.beds set blocked=not blocked where id=cid; result_id:=cid;
 elsif p_action='booking.request' then
  select * into person from public.profiles where id=uid for update;
  perform public.require_true(role_name='resident' and person.property_id is not null,'FORBIDDEN');
  perform public.require_true(not exists(select 1 from public.stays where resident_id=uid and status in ('reserved','active')),'CONFLICT: ask staff for a transfer.');
  perform public.require_true((p_payload->>'preferred_date')::date>=local_today,'VALIDATION: choose today or a future date.');
  pid:=person.property_id;
  insert into public.bookings(resident_id,property_id,preferred_date,note) values(uid,person.property_id,(p_payload->>'preferred_date')::date,note) returning id into result_id;
 elsif p_action='booking.approve' then
  select * into booking from public.bookings where id=cid for update;
  perform public.require_true(public.is_staff(booking.property_id) and booking.status='submitted','FORBIDDEN: request is not awaiting approval.');
  select * into bed from public.beds where id=(p_payload->>'bed_id')::uuid for update;
  perform public.require_true(bed.property_id=booking.property_id and not bed.blocked,'VALIDATION: choose an available bed at this hostel.');
  insert into public.stays(booking_id,resident_id,property_id,bed_id,status,expires_at) values(cid,booking.resident_id,booking.property_id,bed.id,'reserved',now()+interval '48 hours');
  update public.bookings set status='reserved' where id=cid;
  perform public.emit_event(booking.resident_id,'Your bed is reserved','Contact your manager to complete check-in within 48 hours.',cid); result_id:=cid;
 elsif p_action in ('booking.cancel','booking.reject') then
  select * into booking from public.bookings where id=cid for update;
  perform public.require_true((public.is_staff(booking.property_id) or (p_action='booking.cancel' and booking.resident_id=uid)) and booking.status in ('submitted','reserved'),'FORBIDDEN');
  next_status:=case when p_action='booking.cancel' then 'cancelled' else 'rejected' end;
  update public.bookings set status=next_status,decision_note=note where id=cid;
  update public.stays set status='cancelled' where booking_id=cid and status='reserved'; result_id:=cid;
 elsif p_action='stay.check_in' then
  select * into stay from public.stays where id=cid for update;
  select * into person from public.profiles where id=stay.resident_id for update;
  perform public.require_true(public.is_staff(stay.property_id) and stay.status='reserved' and stay.expires_at>now(),'CONFLICT: valid reservation required.');
  perform public.require_true(person.identity_status='verified' and person.verified_birth_date is not null and length(person.full_name)>1 and length(person.emergency_contact)>3,'VALIDATION: verified identity and complete admission required.');
  perform public.require_true(person.verified_birth_date<=local_today-interval '18 years' or (person.guardian_verified and length(person.guardian_consent)>2),'VALIDATION: guardian admission consent required.');
  perform public.require_true(person.monthly_rent>0,'VALIDATION: administrator must set rent first.');
  update public.stays set status='active',started_at=now() where id=cid;
  update public.bookings set status='checked_in' where id=stay.booking_id;
  update public.profiles set billing_anchor=local_today,billing_end=null where id=person.id;
  if person.deposit_required>0 and public.deposit_balance(person.id,stay.property_id)=0 then
   insert into public.charges(resident_id,property_id,kind,label,amount,due_on) values(person.id,stay.property_id,'deposit','Refundable security deposit',person.deposit_required,local_today);
  end if;
  perform public.run_daily_jobs(); perform public.emit_event(person.id,'Welcome to your hostel','Your stay is active. View your room and dues on Home.'); result_id:=cid;
 elsif p_action='stay.move' then
  select * into stay from public.stays where id=cid for update;
  select * into person from public.profiles where id=stay.resident_id for update;
  select * into bed from public.beds where id=(p_payload->>'bed_id')::uuid for update;
  perform public.require_true(stay.status='active' and public.is_staff(stay.property_id) and (bed.property_id=stay.property_id or public.is_admin()) and not bed.blocked and bed.id<>stay.bed_id,'FORBIDDEN: cross-hostel moves require an administrator.');
  perform public.require_true(length(note)>2,'VALIDATION: transfer reason required.');
  update public.stays set status='ended',ended_at=now() where id=cid;
  insert into public.stays(resident_id,property_id,bed_id,status,started_at) values(person.id,bed.property_id,bed.id,'active',now()) returning id into result_id;
  update public.profiles set property_id=bed.property_id where id=person.id;
  if bed.property_id<>stay.property_id then
   update public.laundry_reservations set status='cancelled',note='Hostel transfer' where resident_id=person.id and status='reserved';
   update public.records set status='cancelled',version=version+1 where resident_id=person.id and kind='leave' and status in ('submitted','approved');
  end if;
 elsif p_action='stay.check_out' then
  select * into stay from public.stays where id=cid for update;
  perform public.require_true(public.is_staff(stay.property_id) and stay.status='active' and length(note)>2,'VALIDATION: active stay and checkout reason required.');
  update public.stays set status='ended',ended_at=now() where id=cid;
  update public.profiles set billing_end=local_today where id=stay.resident_id;
  update public.laundry_reservations set status='cancelled',note='Resident checked out' where resident_id=stay.resident_id and status='reserved';
  update public.records set status='cancelled',version=version+1 where resident_id=stay.resident_id and kind='leave' and status in ('submitted','approved');
  perform public.emit_event(stay.resident_id,'Checkout recorded','Your payment history and support remain available.'); result_id:=cid;
 elsif p_action='charge.create' then
  perform public.require_true(public.is_admin() and n>0,'FORBIDDEN');
  select * into person from public.profiles where id=rid;
  kind:=p_payload->>'kind';
  if kind='opening_deposit' then
   insert into public.adjustments(resident_id,property_id,kind,amount,reason,actor_id) values(rid,person.property_id,kind,n,p_payload->>'label',uid) returning id into result_id;
  else
   perform public.require_true(kind in ('deposit','fee','opening_rent'),'VALIDATION: unsupported manual charge.');
   insert into public.charges(resident_id,property_id,kind,label,amount,due_on) values(rid,person.property_id,kind,p_payload->>'label',n,(p_payload->>'due_on')::date) returning id into result_id;
  end if;
 elsif p_action='billing.run' then
  perform public.require_true(public.is_admin(),'FORBIDDEN'); result:=public.run_daily_jobs();
 elsif p_action='payment.submit' then
  select * into charge from public.charges where id=(p_payload->>'charge_id')::uuid for update;
  perform public.require_true(role_name='resident' and charge.resident_id=uid and n>0 and n<=public.charge_balance(charge.id),'VALIDATION: amount must be within your charge balance.');
  perform public.require_true(length(trim(p_payload->>'reference'))>=4 and length(trim(p_payload->>'payer'))>=2 and (p_payload->>'paid_on')::date<=local_today,'VALIDATION: valid payment reference, payer and date required.');
  pid:=charge.property_id;
  select lower(trim(upi_id)) into kind from public.properties where id=charge.property_id;
  perform public.require_true(length(kind)>2,'VALIDATION: hostel payment destination is not configured.');
  insert into public.payments(resident_id,property_id,amount,reference,recipient,paid_on,payer,intended_charge)
   values(uid,charge.property_id,n,upper(regexp_replace(p_payload->>'reference','\s','','g')),kind,(p_payload->>'paid_on')::date,trim(p_payload->>'payer'),charge.id) returning id into result_id;
 elsif p_action='payment.review' then
  select * into payment from public.payments where id=cid for update;
  next_status:=p_payload->>'status';
  perform public.require_true(public.is_staff(payment.property_id) and payment.status in ('submitted','under_review','awaiting_admin') and next_status in ('under_review','needs_correction','awaiting_admin'),'FORBIDDEN');
  update public.payments set status=next_status,note=note||case when p_payload->>'recommendation' is not null then ' · '||(p_payload->>'recommendation') else '' end,reviewed_by=uid where id=cid;
  perform public.emit_event(payment.resident_id,'Payment review updated','Open Payments to view the current status.',cid); result_id:=cid;
 elsif p_action='payment.resubmit' then
  select * into payment from public.payments where id=cid for update;
  perform public.require_true(payment.resident_id=uid and payment.status in ('needs_correction','rejected') and n>0,'FORBIDDEN');
  perform public.require_true(n<=public.charge_balance(payment.intended_charge) and length(trim(p_payload->>'reference'))>=4,'VALIDATION: review amount and reference.');
  update public.payments set amount=n,reference=upper(regexp_replace(p_payload->>'reference','\s','','g')),status='submitted',note=note,reviewed_by=null where id=cid; result_id:=cid;
 elsif p_action='payment.withdraw' then
  update public.payments set status='withdrawn' where id=cid and resident_id=uid and status='submitted' returning id into result_id;
  perform public.require_true(result_id is not null,'FORBIDDEN: already under review.');
 elsif p_action='payment.decide' then
  perform public.require_true(public.is_admin(),'FORBIDDEN');
  select * into payment from public.payments where id=cid for update;
  perform public.require_true(payment.status in ('submitted','under_review','awaiting_admin'),'CONFLICT: payment already decided.');
  next_status:=p_payload->>'status';
  perform public.require_true(next_status in ('verified','rejected'),'VALIDATION');
  if next_status='verified' then
   perform public.require_true((p_payload->>'bank_confirmed')::boolean and length(note)>2,'VALIDATION: confirm bank verification and record its reference.');
   details:=coalesce(p_payload->'allocations',jsonb_build_array(jsonb_build_object('charge_id',payment.intended_charge,'amount',payment.amount)));
   total:=0;
   for item in select value from jsonb_array_elements(details) order by value->>'charge_id' loop
    select * into charge from public.charges where id=(item->>'charge_id')::uuid for update;
    n:=(item->>'amount')::bigint;
    perform public.require_true(charge.resident_id=payment.resident_id and charge.property_id=payment.property_id and n>0 and n<=public.charge_balance(charge.id),'CONFLICT: payment allocation exceeds an eligible balance.');
    insert into public.payment_allocations values(cid,charge.id,n); total:=total+n;
   end loop;
   perform public.require_true(total=payment.amount,'VALIDATION: allocate the complete payment amount.');
  else perform public.require_true(length(note)>2,'VALIDATION: rejection reason required.'); end if;
  update public.payments set status=next_status,verified_by=uid,verified_at=now(),note=note where id=cid;
  perform public.emit_event(payment.resident_id,'Payment '||next_status,'Your payment decision is ready to view.',cid); result_id:=cid;
 elsif p_action='payment.reverse' then
  perform public.require_true(public.is_admin() and length(note)>2,'FORBIDDEN');
  select * into payment from public.payments where id=cid for update;
  perform public.require_true(payment.status='verified','CONFLICT: only a verified payment can be reversed.');
  perform 1 from public.profiles where id=payment.resident_id for update;
  select coalesce(sum(a.amount),0) into total from public.payment_allocations a join public.charges c on c.id=a.charge_id where a.payment_id=cid and c.kind='deposit';
  perform public.require_true(total<=public.deposit_balance(payment.resident_id,payment.property_id),'CONFLICT: deposit has already been used or refunded.');
  update public.payments set status='reversed',note=note where id=cid; result_id:=cid;
 elsif p_action='finance.adjust' then
  perform public.require_true(public.is_admin() and n>0 and length(note)>2,'FORBIDDEN: amount and reason required.');
  kind:=p_payload->>'kind';
  if kind='credit' then
   select * into charge from public.charges where id=cid for update;
   perform public.require_true(n<=public.charge_balance(cid),'CONFLICT: credit exceeds balance.'); rid:=charge.resident_id; pid:=charge.property_id;
  else
   perform public.require_true(kind in ('refund','deposit_deduction'),'VALIDATION');
   perform 1 from public.profiles where id=rid for update;
   perform public.require_true(n<=public.deposit_balance(rid,pid),'CONFLICT: amount exceeds held deposit.');
   perform public.require_true(kind<>'refund' or length(trim(p_payload->>'reference'))>=4,'VALIDATION: external refund reference required.'); cid:=null;
  end if;
  insert into public.adjustments(resident_id,property_id,charge_id,kind,amount,reason,reference,actor_id) values(rid,pid,cid,kind,n,note,nullif(upper(trim(p_payload->>'reference')),''),uid) returning id into result_id;
 elsif p_action='record.create' then
  kind:=p_payload->>'kind'; details:=coalesce(p_payload->'details','{}');
  if role_name='resident' then
   perform public.require_true(kind in ('ticket','leave','rating','deletion','transfer'),'FORBIDDEN');
   select * into person from public.profiles where id=uid; pid:=person.property_id; rid:=uid;
   if kind not in ('ticket','deletion') then perform public.require_true(exists(select 1 from public.stays where resident_id=uid and status='active'),'FORBIDDEN: an active stay is required.'); end if;
  else
   perform public.require_true(public.is_staff(pid) or (public.is_admin() and kind='content'),'FORBIDDEN');
   perform public.require_true(kind in ('task','maintenance','guest','fingerprint','content','feedback','ticket','transfer'),'FORBIDDEN');
   if rid is not null then perform public.require_true(exists(select 1 from public.profiles where id=rid and property_id=pid and role='resident'),'FORBIDDEN: resident does not belong to this property.'); end if;
   if kind='feedback' then perform public.require_true(public.is_admin(),'FORBIDDEN'); end if;
  end if;
  next_status:=case kind when 'content' then 'draft' when 'feedback' then 'published' when 'guest' then 'checked_in' when 'fingerprint' then 'pending' when 'task' then 'scheduled' else 'submitted' end;
  if kind='leave' then
   perform public.require_true((details->>'departure')::timestamptz>=now()-interval '5 minutes' and (details->>'return')::timestamptz>(details->>'departure')::timestamptz,'VALIDATION: choose valid departure and return times.');
   details:=jsonb_build_object('departure',details->>'departure','return',details->>'return','reason',details->>'reason');
  elsif kind='rating' then
   perform public.require_true((details->>'score')::int between 1 and 5,'VALIDATION: rating must be 1–5.');
   insert into public.records(kind,property_id,resident_id,title,status,details,period_key,created_by)
    values(kind,pid,rid,'Weekly cleanliness','submitted',jsonb_build_object('score',(details->>'score')::int,'body',coalesce(details->>'body','')),date_trunc('week',now() at time zone 'Asia/Kolkata')::date,uid)
    on conflict(resident_id,period_key) where records.kind='rating' do update set details=excluded.details,version=records.version+1,updated_at=now() returning id into result_id;
  elsif kind='guest' then
   perform public.require_true(exists(select 1 from public.stays where resident_id=rid and property_id=pid and status='active'),'VALIDATION: active host resident required.');
   details:=details||jsonb_build_object('arrived_at',now());
  elsif kind='task' then
   perform public.require_true((details->>'due_at')::timestamptz is not null,'VALIDATION: task due time required.');
  end if;
  if result_id is null then
   insert into public.records(kind,property_id,resident_id,title,status,details,admin_only,created_by)
    values(kind,pid,rid,trim(p_payload->>'title'),next_status,details,(kind='deletion' or(kind='ticket' and coalesce((p_payload->>'admin_only')::boolean,false))),uid) returning id into result_id;
  end if;
 elsif p_action='record.transition' then
  select * into rec from public.records where id=cid for update;
  perform public.require_true(public.can_record(rec),'FORBIDDEN');
  perform public.require_true(rec.version=(p_payload->>'version')::integer,'STALE_VERSION: refresh this record.');
  next_status:=p_payload->>'status';
  if rec.kind='ticket' then
   if role_name='resident' then
    perform public.require_true((next_status='closed' and rec.status='resolved') or (next_status='reopened' and rec.status in ('resolved','closed')) or next_status='escalated','VALIDATION: invalid ticket action.');
   else perform public.require_true(next_status in ('acknowledged','in_progress','resolved') and rec.status<>'closed','VALIDATION: invalid ticket action.'); end if;
   if next_status='escalated' then update public.records set admin_only=true where id=cid; end if;
  elsif rec.kind='leave' then
   if role_name='resident' then perform public.require_true(next_status='cancelled' and rec.status in ('submitted','approved'),'FORBIDDEN');
   else
    perform public.require_true((rec.status='submitted' and next_status in ('approved','rejected')) or(rec.status='approved' and next_status in ('departed','cancelled')) or(rec.status='departed' and next_status='returned'),'VALIDATION: invalid leave transition.');
    if next_status='approved' then
     select * into person from public.profiles where id=rec.resident_id for update;
     perform public.require_true(person.verified_birth_date is not null,'VALIDATION: verified birth date required.');
     if person.verified_birth_date>((rec.details->>'departure')::timestamptz at time zone 'Asia/Kolkata')::date-interval '18 years' then
      perform public.require_true(person.guardian_verified and length(trim(p_payload->>'guardian_confirmation'))>=3,'VALIDATION: verify guardian contact and record confirmation for this request.');
      update public.records set details=records.details||jsonb_build_object('guardian_confirmation',p_payload->>'guardian_confirmation','guardian_contact',person.guardian_phone,'confirmed_by',uid,'confirmed_at',now()) where id=cid;
     end if;
    end if;
   end if;
  elsif rec.kind='task' then
   perform public.require_true(public.is_staff(rec.property_id) and next_status in ('completed','cancelled') and rec.status='scheduled','FORBIDDEN');
   if next_status='completed' then
    perform public.require_true(length(p_payload->>'worker')>=2 and length(p_payload->>'checklist')>=2 and (p_payload->>'actual_at')::timestamptz<=now(),'VALIDATION: worker, checklist and actual completion time required.');
    update public.records set details=records.details||jsonb_build_object('worker',p_payload->>'worker','checklist',p_payload->>'checklist','actual_at',p_payload->>'actual_at','completed_at',now()) where id=cid;
   end if;
  elsif rec.kind='maintenance' then perform public.require_true(public.is_staff(rec.property_id) and next_status in ('in_progress','resolved','reopened'),'FORBIDDEN');
  elsif rec.kind='guest' then perform public.require_true(public.is_staff(rec.property_id) and rec.status='checked_in' and next_status='checked_out','FORBIDDEN');
  elsif rec.kind='fingerprint' then perform public.require_true(public.is_staff(rec.property_id) and next_status in ('pending','registered','failed'),'FORBIDDEN');
  elsif rec.kind='content' then perform public.require_true(public.is_staff(rec.property_id) and next_status in ('published','archived','draft'),'FORBIDDEN');
  elsif rec.kind in ('deletion','transfer') then perform public.require_true(public.is_admin() and next_status in ('processing','needs_information','completed','rejected'),'FORBIDDEN');
   perform public.require_true(next_status<>'completed' or (rec.kind='transfer' and exists(select 1 from public.stays s where s.resident_id=rec.resident_id and s.status='active' and s.property_id<>rec.property_id)),'VALIDATION: complete the account/transfer action before closing this request.');
  else raise exception 'VALIDATION: unsupported record action.'; end if;
  update public.records set status=next_status,version=version+1,updated_at=now(),details=records.details||jsonb_build_object('last_note',note,'last_action_at',now()) where id=cid;
  perform public.emit_event(rec.resident_id,'Request updated','Open your requests to see the latest decision.',cid); result_id:=cid;
 elsif p_action='record.message' then
  select * into rec from public.records where id=cid;
  perform public.require_true(public.can_record(rec) and rec.kind='ticket','FORBIDDEN');
  insert into public.messages(record_id,author_id,body) values(cid,uid,p_payload->>'body') returning id into result_id;
 elsif p_action='machine.create' then
  perform public.require_true(public.is_staff(pid),'FORBIDDEN');
  insert into public.machines(property_id,name,start_hour,end_hour) values(pid,p_payload->>'name',coalesce((p_payload->>'start_hour')::int,7),coalesce((p_payload->>'end_hour')::int,22)) returning id into result_id; perform public.run_daily_jobs();
 elsif p_action='laundry.reserve' then
  select * into slot from public.laundry_slots where id=cid for update;
  perform public.require_true(role_name='resident' and public.can_property(slot.property_id) and not slot.blocked and slot.starts_at>now() and slot.starts_at<now()+interval '7 days','CONFLICT: this slot is unavailable.');
  perform public.require_true(exists(select 1 from public.stays where resident_id=uid and status='active'),'FORBIDDEN: active stay required.');
  insert into public.laundry_reservations(slot_id,resident_id,property_id,local_day) values(cid,uid,slot.property_id,(slot.starts_at at time zone 'Asia/Kolkata')::date) returning id into result_id;
 elsif p_action='laundry.cancel' then
  select * into reservation from public.laundry_reservations where id=cid for update;
  select * into slot from public.laundry_slots where id=reservation.slot_id;
  perform public.require_true(reservation.status='reserved' and (public.is_staff(reservation.property_id) or(reservation.resident_id=uid and slot.starts_at>now()+interval '1 hour')),'FORBIDDEN: cancellation cutoff has passed.');
  update public.laundry_reservations set status='cancelled',note=note where id=cid;
  perform public.emit_event(reservation.resident_id,'Laundry reservation cancelled','Your slot has been released.',cid); result_id:=cid;
 elsif p_action='laundry.block' then
  select * into slot from public.laundry_slots where id=cid for update;
  perform public.require_true(public.is_staff(slot.property_id) and length(note)>2,'FORBIDDEN: maintenance reason required.');
  for reservation in select * from public.laundry_reservations where slot_id=cid and status='reserved' for update loop
   update public.laundry_reservations set status='cancelled',note=note where id=reservation.id;
   perform public.emit_event(reservation.resident_id,'Laundry maintenance','Your reservation was cancelled. Please choose another slot.',reservation.id);
  end loop;
  update public.laundry_slots set blocked=not blocked where id=cid; result_id:=cid;
 elsif p_action='expense.create' then
  kind:=p_payload->>'kind';
  perform public.require_true(public.is_staff(pid) and n>0 and kind in ('expense','salary') and (kind<>'salary' or public.is_admin()),'FORBIDDEN');
  perform public.require_true(kind='salary' or lower(p_payload->>'category') not like '%salary%','FORBIDDEN: salary records are administrator-only.');
  insert into public.expenses(property_id,kind,title,category,amount,incurred_on,payee,created_by) values(pid,kind,p_payload->>'title',p_payload->>'category',n,(p_payload->>'incurred_on')::date,coalesce(p_payload->>'payee',''),uid) returning id into result_id;
 elsif p_action='expense.decide' then
  perform public.require_true(public.is_admin() and p_payload->>'status' in ('approved','rejected'),'FORBIDDEN');
  update public.expenses set status=p_payload->>'status',note=note where id=cid and status='submitted' returning id into result_id;
  perform public.require_true(result_id is not null,'CONFLICT: expense already decided.');
 elsif p_action='expense.pay' then
  select * into expense from public.expenses where id=cid for update;
  perform public.require_true(public.is_staff(expense.property_id) and (expense.kind<>'salary' or public.is_admin()) and expense.status='approved' and n>0,'FORBIDDEN');
  select coalesce(sum(amount),0) into total from public.disbursements where expense_id=cid and status in ('submitted','verified');
  perform public.require_true(total+n<=expense.amount and length(p_payload->>'reference')>=4,'CONFLICT: payment exceeds remaining amount or lacks a reference.');
  insert into public.disbursements(expense_id,amount,reference,paid_on,created_by) values(cid,n,upper(trim(p_payload->>'reference')),(p_payload->>'paid_on')::date,uid) returning id into result_id;
 elsif p_action='expense.verify_payment' then
  perform public.require_true(public.is_admin() and p_payload->>'status' in ('verified','rejected','reversed') and length(note)>2,'FORBIDDEN: administrator confirmation required.');
  select * into disb from public.disbursements where id=cid for update;
  perform public.require_true((disb.status='submitted' and p_payload->>'status' in ('verified','rejected')) or (disb.status='verified' and p_payload->>'status'='reversed'),'CONFLICT');
  update public.disbursements set status=p_payload->>'status',verified_by=uid where id=cid; result_id:=cid;
 elsif p_action='task.repeat' then
  result:=public.configure_task_repeat(cid,p_payload); result_id:=cid;
 elsif p_action='retention.configure' then
  result:=public.configure_retention(p_payload);
 elsif p_action='retention.hold' then
  result:=public.configure_hold(p_payload);
 elsif p_action='notification.read' then
  update public.notifications set read_at=now() where id=cid and user_id=uid returning id into result_id;
 elsif p_action='device.register' then
  perform public.require_true(length(p_payload->>'token') between 20 and 4096,'VALIDATION: invalid device token.');
  delete from public.device_tokens where token=p_payload->>'token';
  insert into public.device_tokens(user_id,token) values(uid,p_payload->>'token'); result_id:=uid;
 elsif p_action='device.remove' then
  delete from public.device_tokens where user_id=uid and token=p_payload->>'token'; result_id:=uid;
 else raise exception 'VALIDATION: unknown action %',p_action;
 end if;
 if p_action in ('booking.request','payment.submit','expense.create','record.create') and result_id is not null then
  perform public.notify_staff(pid,case when p_action='record.create' then coalesce((select admin_only from public.records where id=result_id),false) when p_action='expense.create' then kind='salary' else false end,'New review item',result_id);
 end if;
 if p_action='record.transition' and rec.kind='content' and next_status='published' then perform public.publish_notice(result_id); end if;
 result:=coalesce(result,jsonb_build_object('id',result_id,'ok',true));
 -- Audit reasons and identifiers, not raw profile, guardian or uploaded document content.
 insert into public.audit_events(actor_id,action,record_id,details) values(uid,p_action,result_id,jsonb_strip_nulls(jsonb_build_object('note',nullif(note,''),'status',p_payload->>'status','amount',case when n>0 then n end)));
 insert into public.command_results values(uid,p_request_id,p_action,p_payload,result,now());
 return result;
end $$;

revoke execute on function public.app_command(text,jsonb,uuid),public.session_profile() from public,anon;
grant execute on function public.app_command(text,jsonb,uuid),public.session_profile() to authenticated;


-- Migration: 202612110003_reads_media.sql
create function public.records_page(p_kind text,p_offset integer default 0) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
begin
 perform public.require_true(public.app_role() in ('resident','manager','admin'),'FORBIDDEN');
 return coalesce((select jsonb_agg(to_jsonb(r)) from (select * from public.records r where kind=p_kind and public.can_record(r) order by created_at desc,id limit 50 offset greatest(p_offset,0)) r),'[]');
end $$;

create function public.app_snapshot() returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
declare result jsonb; role_name text:=public.app_role(); begin
 perform public.require_true(role_name in ('resident','manager','admin'),'FORBIDDEN: account is unverified, suspended, or needs MFA.');
 result:=jsonb_build_object(
 'profile',(select to_jsonb(p) from public.profiles p where id=auth.uid()),
 'properties',coalesce((select jsonb_agg(to_jsonb(p)) from public.properties p where public.can_property(id)),'[]'),
 'profiles',coalesce((select jsonb_agg(to_jsonb(p)) from (select * from public.profiles where id=auth.uid() or public.is_admin() or(role='resident' and public.is_staff(property_id)) order by full_name limit 1100)p),'[]'),
 'beds',coalesce((select jsonb_agg(to_jsonb(b)||jsonb_build_object('occupancy',case when b.blocked then 'maintenance' else coalesce((select case when status='active' then 'occupied' else 'reserved' end from public.stays where bed_id=b.id and status in ('reserved','active')),'available') end)) from public.beds b where public.can_property(property_id)),'[]'),
 'bookings',coalesce((select jsonb_agg(to_jsonb(b)) from (select * from public.bookings where public.can_resident(resident_id,property_id) order by created_at desc limit 200)b),'[]'),
 'stays',coalesce((select jsonb_agg(to_jsonb(s)) from (select * from public.stays where public.can_resident(resident_id,property_id) order by created_at desc limit 1200)s),'[]'),
 'charges',coalesce((select jsonb_agg(to_jsonb(c)||jsonb_build_object('balance',public.charge_balance(c.id))) from (select * from public.charges where public.can_resident(resident_id,property_id) order by due_on desc,id limit 200)c),'[]'),
 'payments',coalesce((select jsonb_agg(to_jsonb(p)) from (select * from public.payments where public.can_resident(resident_id,property_id) order by created_at desc limit 200)p),'[]'),
 'adjustments',coalesce((select jsonb_agg(to_jsonb(a)) from (select * from public.adjustments where public.can_resident(resident_id,property_id) order by created_at desc limit 200)a),'[]'),
 'machines',coalesce((select jsonb_agg(to_jsonb(m)) from public.machines m where public.can_property(property_id)),'[]'),
 'slots',coalesce((select jsonb_agg(to_jsonb(s)||jsonb_build_object('available',not s.blocked and not exists(select 1 from public.laundry_reservations where slot_id=s.id and status='reserved'))) from public.laundry_slots s where public.can_property(property_id) and starts_at>now() and starts_at<now()+interval '7 days'),'[]'),
 'reservations',coalesce((select jsonb_agg(to_jsonb(r)) from (select * from public.laundry_reservations where public.can_resident(resident_id,property_id) order by created_at desc limit 200)r),'[]'),
 'expenses',coalesce((select jsonb_agg(to_jsonb(e)||jsonb_build_object('paid',coalesce((select sum(amount) from public.disbursements where expense_id=e.id and status='verified'),0))) from (select * from public.expenses where public.is_admin() or(kind='expense' and public.is_staff(property_id)) order by created_at desc limit 200)e),'[]'),
 'disbursements',coalesce((select jsonb_agg(to_jsonb(d)) from public.disbursements d join public.expenses e on e.id=d.expense_id where public.is_admin() or(e.kind='expense' and public.is_staff(e.property_id))),'[]'),
 'notifications',coalesce((select jsonb_agg(to_jsonb(n)) from(select * from public.notifications where user_id=auth.uid() order by created_at desc limit 50)n),'[]'),
 'attachments',coalesce((select jsonb_agg(jsonb_build_object('id',a.id,'owner_id',a.owner_id,'purpose',a.purpose,'parent_id',a.parent_id,'status',a.status,'created_at',a.created_at)) from public.attachments a where status='complete' and (owner_id=auth.uid() or public.is_admin() or(a.purpose<>'identity' and public.is_staff(a.property_id) and
 case a.purpose when 'record' then exists(select 1 from public.records r where r.id=a.parent_id and public.can_record(r)) when 'expense' then exists(select 1 from public.expenses e where e.id=a.parent_id and e.kind='expense') else true end))),'[]'),
 'records',coalesce((select jsonb_agg(to_jsonb(r)) from(select * from public.records r where public.can_record(r) order by created_at desc limit 500)r),'[]'),
 'messages',coalesce((select jsonb_agg(to_jsonb(m)) from public.messages m join public.records r on r.id=m.record_id where public.can_record(r)),'[]'),
 'ratings',coalesce((select jsonb_agg(to_jsonb(s)) from(select property_id,period_key,round(avg((details->>'score')::numeric),1) score,count(*) responses from public.records where kind='rating' and public.is_staff(property_id) and (public.is_admin() or period_key<date_trunc('week',now() at time zone 'Asia/Kolkata')::date) group by property_id,period_key having count(*)>=5 or public.is_admin())s),'[]'),
 'task_summaries',coalesce((select jsonb_agg(jsonb_build_object('id',r.id,'title',r.title,'status',r.status,'due_at',r.details->>'due_at')) from public.records r where kind='task' and public.can_property(property_id) and updated_at>now()-interval '7 days'),'[]'),
 'assignments',coalesce((select jsonb_agg(to_jsonb(a)) from public.manager_properties a where public.is_admin() or user_id=auth.uid()),'[]'),
 'audit',case when public.is_admin() then coalesce((select jsonb_agg(to_jsonb(a)) from(select * from public.audit_events order by created_at desc limit 100)a),'[]') else '[]'::jsonb end,
 'storage_bytes',case when public.is_admin() then (select coalesce(sum(bytes),0) from public.attachments where status in ('complete','reserved')) else null end,
 'resident_due',case when role_name='resident' then (select coalesce(sum(public.charge_balance(id)),0) from public.charges where resident_id=auth.uid()) else null end,
 'dashboard_counts',coalesce((select jsonb_agg(jsonb_build_object('property_id',h.id,'payment_reviews',(select count(*) from public.payments where property_id=h.id and status in ('submitted','under_review','awaiting_admin')),'open_requests',(select count(*) from public.records where property_id=h.id and kind='ticket' and status not in ('closed','resolved') and public.can_record(records)))) from public.properties h where public.is_staff(h.id)),'[]'),
 'generated_at',now());
 return result;
end $$;

create function public.report_summary(p_from date,p_to date,p_property uuid default null) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
begin
 perform public.require_true(public.app_role() in ('manager','admin') and p_from<=p_to,'FORBIDDEN');
 return coalesce((select jsonb_agg(jsonb_build_object(
 'property_id',h.id,'property',h.name,
 'serviceable_beds',(select count(*) from public.beds where property_id=h.id and not blocked),
 'occupied',(select count(*) from public.stays where property_id=h.id and status='active'),
 'reserved',(select count(*) from public.stays where property_id=h.id and status='reserved'),
 'billed',coalesce((select sum(amount) from public.charges where property_id=h.id and kind='rent' and due_on between p_from and p_to),0),
 'rent_collected',coalesce((select sum(a.amount) from public.payment_allocations a join public.payments p on p.id=a.payment_id join public.charges c on c.id=a.charge_id where c.property_id=h.id and c.kind in ('rent','opening_rent') and p.status='verified' and p.paid_on between p_from and p_to),0),
 'outstanding',coalesce((select sum(public.charge_balance(id)) from public.charges where property_id=h.id and due_on<=p_to),0),
 'deposit_held',coalesce((select sum(public.deposit_balance(id,h.id)) from public.profiles where role='resident'),0),
 'expenses_paid',coalesce((select sum(d.amount) from public.disbursements d join public.expenses e on e.id=d.expense_id where e.property_id=h.id and e.kind='expense' and d.status='verified' and d.paid_on between p_from and p_to),0),
 'salaries_paid',case when public.is_admin() then coalesce((select sum(d.amount) from public.disbursements d join public.expenses e on e.id=d.expense_id where e.property_id=h.id and e.kind='salary' and d.status='verified' and d.paid_on between p_from and p_to),0) else null end,
 'tasks_due',(select count(*) from public.records where property_id=h.id and kind='task' and (details->>'due_at')::timestamptz >= p_from::timestamp at time zone 'Asia/Kolkata' and (details->>'due_at')::timestamptz < (p_to+1)::timestamp at time zone 'Asia/Kolkata'),
 'tasks_completed',(select count(*) from public.records where property_id=h.id and kind='task' and status='completed' and (updated_at at time zone 'Asia/Kolkata')::date between p_from and p_to),
 'open_complaints',(select count(*) from public.records where property_id=h.id and kind='ticket' and status not in ('closed','resolved') and public.can_record(records)),
 'open_maintenance',(select count(*) from public.records where property_id=h.id and kind='maintenance' and status not in ('closed','resolved'))
 )) from public.properties h where public.is_staff(h.id) and(p_property is null or h.id=p_property)),'[]');
end $$;

create function public.authorize_attachment(p_id uuid) returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare a public.attachments; ok boolean; begin
 select * into a from public.attachments where id=p_id and status='complete';
 ok:=public.is_admin() or(a.owner_id=auth.uid() and public.app_role()='resident');
 if not ok and public.is_staff(a.property_id) then
  ok:=case a.purpose when 'identity' then false when 'payment' then true
   when 'record' then exists(select 1 from public.records r where id=a.parent_id and public.can_record(r))
   when 'expense' then exists(select 1 from public.expenses where id=a.parent_id and kind='expense') else false end;
 end if;
 perform public.require_true(ok and a.id is not null,'FORBIDDEN');
 insert into public.audit_events(actor_id,action,record_id) values(auth.uid(),'attachment.read',p_id);
 return jsonb_build_object('path',a.object_path);
end $$;
create function public.reserve_attachment(p_purpose text,p_parent uuid,p_bytes integer) returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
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
 select coalesce(sum(bytes),0) into total from public.attachments where status='complete' or(status='reserved' and expires_at>now());
 perform public.require_true(total+p_bytes<900000000,'QUOTA_REACHED: new uploads are paused. Contact the hostel office.');
 perform public.require_true((select count(*) from public.attachments where parent_id=p_parent and purpose=p_purpose and (status='complete' or(status='reserved' and expires_at>now())))<case when p_purpose in ('identity','record') then 2 else 1 end,'VALIDATION: attachment limit reached.');
 path:=p_purpose||'/'||aid::text||'.jpg';
 insert into public.attachments(id,owner_id,property_id,purpose,parent_id,object_path,bytes) values(aid,coalesce(rid,auth.uid()),pid,p_purpose,p_parent,path,p_bytes);
 return jsonb_build_object('id',aid,'path',path);
end $$;
revoke execute on function public.records_page(text,integer),public.app_snapshot(),public.report_summary(date,date,uuid),public.authorize_attachment(uuid),public.reserve_attachment(text,uuid,integer) from public,anon;
grant execute on function public.records_page(text,integer),public.app_snapshot(),public.report_summary(date,date,uuid),public.authorize_attachment(uuid),public.reserve_attachment(text,uuid,integer) to authenticated;


-- Migration: 202612110004_platform.sql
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


-- Migration: 202612110005_operations_privacy.sql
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


-- Migration: 202612110006_reporting.sql
create function public.entity_page(p_table text,p_offset integer default 0) returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
declare result jsonb; scope text; extra text:=''; ordering text:='created_at desc,id'; begin
 perform public.require_true(public.app_role() in ('resident','manager','admin'),'FORBIDDEN');
 perform public.require_true(p_table in ('charges','payments','bookings','adjustments','expenses'),'FORBIDDEN');
 scope:='public.can_resident(resident_id,property_id)';
 if p_table='charges' then extra:=',public.charge_balance(t.id) as balance'; ordering:='due_on desc,id'; end if;
 if p_table='expenses' then
  scope:='public.is_admin() or (kind=''expense'' and public.is_staff(property_id))';
  extra:=',coalesce((select sum(d.amount) from public.disbursements d where d.expense_id=t.id and d.status=''verified''),0) as paid';
 end if;
 execute format('select coalesce(jsonb_agg(to_jsonb(q)),''[]''::jsonb) from (select t.* %s from public.%I t where %s order by %s limit 100 offset $1) q',extra,p_table,scope,ordering) into result using greatest(p_offset,0);
 return result;
end $$;

create function public.report_activity(p_from date,p_to date,p_property uuid default null) returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
begin
 perform public.require_true(public.app_role() in ('manager','admin') and p_from<=p_to and p_to-p_from<=730,'VALIDATION: choose a range of at most two years.');
 return jsonb_build_object(
 'months',coalesce((select jsonb_agg(to_jsonb(q)) from (
  select h.id property_id,h.name property,to_char(m,'YYYY-MM') as "month",
  (select count(*) from public.records r where r.property_id=h.id and r.kind='maintenance' and (r.created_at at time zone 'Asia/Kolkata')>=m and (r.created_at at time zone 'Asia/Kolkata')<m+interval '1 month' and (r.created_at at time zone 'Asia/Kolkata')::date between p_from and p_to) maintenance_opened,
  (select count(*) from public.records r where r.property_id=h.id and r.kind='task' and r.status='completed' and (r.details->>'actual_at')::timestamptz>(r.details->>'due_at')::timestamptz and (r.updated_at at time zone 'Asia/Kolkata')>=m and (r.updated_at at time zone 'Asia/Kolkata')<m+interval '1 month' and (r.updated_at at time zone 'Asia/Kolkata')::date between p_from and p_to) tasks_completed_late,
  (select count(*) from public.records r where r.property_id=h.id and r.kind='task' and r.status='scheduled' and (r.details->>'due_at')::timestamptz<now() and ((r.details->>'due_at')::timestamptz at time zone 'Asia/Kolkata')>=m and ((r.details->>'due_at')::timestamptz at time zone 'Asia/Kolkata')<m+interval '1 month' and ((r.details->>'due_at')::timestamptz at time zone 'Asia/Kolkata')::date between p_from and p_to) tasks_missed
  from public.properties h cross join generate_series(date_trunc('month',p_from::timestamp),date_trunc('month',p_to::timestamp),interval '1 month') m
  where public.is_staff(h.id) and(p_property is null or h.id=p_property) order by m,h.name
 )q),'[]'),
 'managers',case when public.is_admin() then coalesce((select jsonb_agg(to_jsonb(q)) from (
  select p.id,p.full_name,
  (select count(*) from public.records r where r.created_by=p.id and (r.created_at at time zone 'Asia/Kolkata')::date between p_from and p_to and (p_property is null or r.property_id=p_property)) entries,
  (select count(*) from public.payments x where x.reviewed_by=p.id and (x.created_at at time zone 'Asia/Kolkata')::date between p_from and p_to and (p_property is null or x.property_id=p_property)) payments_reviewed
  from public.profiles p where p.role='manager' and (p_property is null or exists(select 1 from public.manager_properties a where a.user_id=p.id and a.property_id=p_property))
 )q),'[]') else '[]'::jsonb end);
end $$;
create function public.report_export(p_from date,p_to date,p_property uuid default null) returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare data jsonb; begin
 data:=public.report_summary(p_from,p_to,p_property);
 insert into public.audit_events(actor_id,action,details) values(auth.uid(),'report.export',jsonb_build_object('from',p_from,'to',p_to,'property_id',p_property));
 return data;
end $$;
revoke execute on function public.entity_page(text,integer),public.report_activity(date,date,uuid),public.report_export(date,date,uuid) from public,anon;
grant execute on function public.entity_page(text,integer),public.report_activity(date,date,uuid),public.report_export(date,date,uuid) to authenticated;
notify pgrst,'reload schema';


-- Migration: 202612110007_notifications.sql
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


-- Migration: 202612110008_laundry_two_day_window.sql
-- Today and tomorrow refer to hostel calendar days (Asia/Kolkata), not a rolling 48 hours.
-- Keep existing future reservations available for cancellation; do not silently cancel them.
create function public.laundry_bookable_at(p_start timestamptz,p_now timestamptz) returns boolean
language sql immutable set search_path=public,pg_temp as $$
 select p_start>p_now and (p_start at time zone 'Asia/Kolkata')::date
 between (p_now at time zone 'Asia/Kolkata')::date and (p_now at time zone 'Asia/Kolkata')::date+1
$$;
create function public.guard_laundry_booking() returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
declare slot public.laundry_slots; begin
 if new.status<>'reserved' then return new; end if;
 if TG_OP='UPDATE' then
  if old.status='reserved' and old.slot_id=new.slot_id and old.resident_id=new.resident_id then return new; end if;
 end if;
 select * into slot from public.laundry_slots where id=new.slot_id for update;
 perform public.require_true(public.laundry_bookable_at(slot.starts_at,now()),'VALIDATION: choose a future hour today or tomorrow (hostel time).');
 perform public.require_true(not slot.blocked and exists(select 1 from public.machines where id=slot.machine_id and active),'CONFLICT: this washer is unavailable.');
 new.local_day:=(slot.starts_at at time zone 'Asia/Kolkata')::date;
 return new;
end $$;
create trigger laundry_booking_window before insert or update on public.laundry_reservations
for each row execute function public.guard_laundry_booking();
revoke execute on function public.laundry_bookable_at(timestamptz,timestamptz),public.guard_laundry_booking() from public,anon,authenticated;

create or replace function public.run_daily_jobs() returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare p public.profiles; d date; due date; n int:=0; today date := (now() at time zone 'Asia/Kolkata')::date;
begin
 for p in select * from public.profiles where billing_anchor is not null and role='resident' and monthly_rent>0 for update loop
  for d in select generate_series(date_trunc('month',p.billing_anchor),date_trunc('month',today),interval '1 month')::date loop
   due:=public.billing_day(p.billing_anchor,d);
   if due<=today and due>=p.billing_anchor and (p.billing_end is null or due<p.billing_end) then
    if p.next_rent is not null and due>=p.next_rent_effective and not exists(select 1 from public.charges where resident_id=p.id and kind='rent' and period_start=due) then
     update public.profiles set monthly_rent=next_rent,next_rent=null,next_rent_effective=null where id=p.id returning * into p;
    end if;
    insert into public.charges(resident_id,property_id,kind,label,amount,due_on,period_start)
     values(p.id,p.property_id,'rent','Monthly rent · '||to_char(due,'Mon YYYY'),p.monthly_rent,due,due) on conflict do nothing;
    if found then n:=n+1; perform public.emit_event(p.id,'Rent is due','Your monthly charge is ready to view.'); end if;
   end if;
  end loop;
 end loop;
 update public.bookings set status='expired' where id in(select booking_id from public.stays where status='reserved' and expires_at<now());
 update public.stays set status='expired' where status='reserved' and expires_at<now();
 update public.laundry_reservations r set status='elapsed' from public.laundry_slots s where s.id=r.slot_id and r.status='reserved' and s.ends_at<=now();
 insert into public.laundry_slots(machine_id,property_id,starts_at,ends_at)
 select m.id,m.property_id,((today+day)::timestamp+make_interval(hours=>hour)) at time zone 'Asia/Kolkata',((today+day)::timestamp+make_interval(hours=>hour+1)) at time zone 'Asia/Kolkata'
 from public.machines m cross join generate_series(0,1) day cross join generate_series(0,23) hour
 where m.active and hour>=m.start_hour and hour<m.end_hour on conflict do nothing;
 perform public.run_recurring_tasks();
 perform public.run_due_reminders();
 return jsonb_build_object('charges_created',n);
end $$;

create or replace function public.app_snapshot() returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
declare result jsonb; role_name text:=public.app_role(); begin
 perform public.require_true(role_name in ('resident','manager','admin'),'FORBIDDEN: account is unverified, suspended, or needs MFA.');
 result:=jsonb_build_object(
 'profile',(select to_jsonb(p) from public.profiles p where id=auth.uid()),
 'properties',coalesce((select jsonb_agg(to_jsonb(p)) from public.properties p where public.can_property(id)),'[]'),
 'profiles',coalesce((select jsonb_agg(to_jsonb(p)) from (select * from public.profiles where id=auth.uid() or public.is_admin() or(role='resident' and public.is_staff(property_id)) order by full_name limit 1100)p),'[]'),
 'beds',coalesce((select jsonb_agg(to_jsonb(b)||jsonb_build_object('occupancy',case when b.blocked then 'maintenance' else coalesce((select case when status='active' then 'occupied' else 'reserved' end from public.stays where bed_id=b.id and status in ('reserved','active')),'available') end)) from public.beds b where public.can_property(property_id)),'[]'),
 'bookings',coalesce((select jsonb_agg(to_jsonb(b)) from (select * from public.bookings where public.can_resident(resident_id,property_id) order by created_at desc limit 200)b),'[]'),
 'stays',coalesce((select jsonb_agg(to_jsonb(s)) from (select * from public.stays where public.can_resident(resident_id,property_id) order by created_at desc limit 1200)s),'[]'),
 'charges',coalesce((select jsonb_agg(to_jsonb(c)||jsonb_build_object('balance',public.charge_balance(c.id))) from (select * from public.charges where public.can_resident(resident_id,property_id) order by due_on desc,id limit 200)c),'[]'),
 'payments',coalesce((select jsonb_agg(to_jsonb(p)) from (select * from public.payments where public.can_resident(resident_id,property_id) order by created_at desc limit 200)p),'[]'),
 'adjustments',coalesce((select jsonb_agg(to_jsonb(a)) from (select * from public.adjustments where public.can_resident(resident_id,property_id) order by created_at desc limit 200)a),'[]'),
 'machines',coalesce((select jsonb_agg(to_jsonb(m)) from public.machines m where public.can_property(property_id)),'[]'),
 'slots',coalesce((select jsonb_agg(to_jsonb(s)||jsonb_build_object('available',public.laundry_bookable_at(s.starts_at,now()) and not s.blocked and exists(select 1 from public.machines m where m.id=s.machine_id and m.active) and not exists(select 1 from public.laundry_reservations where slot_id=s.id and status='reserved')) order by s.starts_at,s.machine_id)
 from public.laundry_slots s where public.can_property(property_id) and (
 ((s.starts_at at time zone 'Asia/Kolkata')::date between (now() at time zone 'Asia/Kolkata')::date and (now() at time zone 'Asia/Kolkata')::date+1)
 or exists(select 1 from public.laundry_reservations r where r.slot_id=s.id and r.status='reserved' and public.can_resident(r.resident_id,r.property_id))
 )),'[]'),
 'reservations',coalesce((select jsonb_agg(to_jsonb(r)) from (select * from public.laundry_reservations where public.can_resident(resident_id,property_id) order by created_at desc limit 200)r),'[]'),
 'expenses',coalesce((select jsonb_agg(to_jsonb(e)||jsonb_build_object('paid',coalesce((select sum(amount) from public.disbursements where expense_id=e.id and status='verified'),0))) from (select * from public.expenses where public.is_admin() or(kind='expense' and public.is_staff(property_id)) order by created_at desc limit 200)e),'[]'),
 'disbursements',coalesce((select jsonb_agg(to_jsonb(d)) from public.disbursements d join public.expenses e on e.id=d.expense_id where public.is_admin() or(e.kind='expense' and public.is_staff(e.property_id))),'[]'),
 'notifications',coalesce((select jsonb_agg(to_jsonb(n)) from(select * from public.notifications where user_id=auth.uid() order by created_at desc limit 50)n),'[]'),
 'attachments',coalesce((select jsonb_agg(jsonb_build_object('id',a.id,'owner_id',a.owner_id,'purpose',a.purpose,'parent_id',a.parent_id,'status',a.status,'created_at',a.created_at)) from public.attachments a where status='complete' and (owner_id=auth.uid() or public.is_admin() or(a.purpose<>'identity' and public.is_staff(a.property_id) and
 case a.purpose when 'record' then exists(select 1 from public.records r where r.id=a.parent_id and public.can_record(r)) when 'expense' then exists(select 1 from public.expenses e where e.id=a.parent_id and e.kind='expense') else true end))),'[]'),
 'records',coalesce((select jsonb_agg(to_jsonb(r)) from(select * from public.records r where public.can_record(r) order by created_at desc limit 500)r),'[]'),
 'messages',coalesce((select jsonb_agg(to_jsonb(m)) from public.messages m join public.records r on r.id=m.record_id where public.can_record(r)),'[]'),
 'ratings',coalesce((select jsonb_agg(to_jsonb(s)) from(select property_id,period_key,round(avg((details->>'score')::numeric),1) score,count(*) responses from public.records where kind='rating' and public.is_staff(property_id) and (public.is_admin() or period_key<date_trunc('week',now() at time zone 'Asia/Kolkata')::date) group by property_id,period_key having count(*)>=5 or public.is_admin())s),'[]'),
 'task_summaries',coalesce((select jsonb_agg(jsonb_build_object('id',r.id,'title',r.title,'status',r.status,'due_at',r.details->>'due_at')) from public.records r where kind='task' and public.can_property(property_id) and updated_at>now()-interval '7 days'),'[]'),
 'assignments',coalesce((select jsonb_agg(to_jsonb(a)) from public.manager_properties a where public.is_admin() or user_id=auth.uid()),'[]'),
 'audit',case when public.is_admin() then coalesce((select jsonb_agg(to_jsonb(a)) from(select * from public.audit_events order by created_at desc limit 100)a),'[]') else '[]'::jsonb end,
 'storage_bytes',case when public.is_admin() then (select coalesce(sum(bytes),0) from public.attachments where status in ('complete','reserved')) else null end,
 'resident_due',case when role_name='resident' then (select coalesce(sum(public.charge_balance(id)),0) from public.charges where resident_id=auth.uid()) else null end,
 'dashboard_counts',coalesce((select jsonb_agg(jsonb_build_object('property_id',h.id,'payment_reviews',(select count(*) from public.payments where property_id=h.id and status in ('submitted','under_review','awaiting_admin')),'open_requests',(select count(*) from public.records where property_id=h.id and kind='ticket' and status not in ('closed','resolved') and public.can_record(records)))) from public.properties h where public.is_staff(h.id)),'[]'),
 'generated_at',now());
 return result;
end $$;

notify pgrst,'reload schema';


-- Migration: 202612120009_profile_appearance.sql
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


-- Migration: 202612120010_more_profile_avatars.sql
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


-- Migration: 202612210011_release_media_quota.sql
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


-- Migration: 202612210012_all_role_account_deletion.sql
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


-- Migration: 202612210013_admissions.sql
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


-- Migration: 202612210014_calendar_rules.sql
-- Date-only inputs represent hostel days. Instants must carry their zone.
alter table public.bookings add column arrival_on date;
alter table public.adjustments add column effective_on date;

create function public.hostel_date(raw text, first_day date, last_day date, reason text) returns date
language plpgsql set search_path=public,pg_temp as $$
declare d date;
begin
 perform public.require_true(raw ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$','VALIDATION: choose a valid date.');
 d:=raw::date;
 perform public.require_true(d between first_day and last_day,'VALIDATION: '||reason);
 return d;
exception when datetime_field_overflow or invalid_datetime_format then
 raise exception 'VALIDATION: choose a valid date.';
end $$;

create function public.hostel_instant(raw text) returns timestamptz
language plpgsql set search_path=public,pg_temp as $$
declare t timestamptz;
begin
 perform public.require_true(raw ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T([01][0-9]|2[0-3]):[0-5][0-9](:[0-5][0-9]([.][0-9]+)?)?(Z|[+-][0-9]{2}:[0-5][0-9])$',
   'VALIDATION: choose a date and time with a timezone.');
 t:=raw::timestamptz;
 perform public.require_true(t < timestamptz '2101-01-01 00:00:00+05:30','VALIDATION: choose a time through 31/12/2100.');
 return t;
exception when datetime_field_overflow or invalid_datetime_format or invalid_time_zone_displacement_value then
 raise exception 'VALIDATION: choose a valid date and time.';
end $$;
revoke all on function public.hostel_date(text,date,date,text),public.hostel_instant(text) from public,anon,authenticated;

alter function public.app_command(text,jsonb,uuid) rename to app_command_before_calendar;
revoke all on function public.app_command_before_calendar(text,jsonb,uuid) from public,anon,authenticated;
create function public.app_command(p_action text,p_payload jsonb,p_request_id uuid) returns jsonb
language plpgsql security definer set search_path=public,pg_temp set timezone='Asia/Kolkata' as $$
declare
 result jsonb; kind text:=p_payload->>'kind'; details jsonb:=p_payload->'details';
 earliest constant date:=date '1900-01-01'; latest constant date:=date '2100-12-31';
 d date; t timestamptz; rec public.records; cid uuid;
begin
 perform public.require_true(public.app_role() in ('resident','manager','admin') and p_request_id is not null,'FORBIDDEN');
 perform public.require_true(octet_length(p_payload::text)<=24000,'VALIDATION: request is too large.');
 -- Replays must still return the original result after a cutoff or midnight.
 perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text||p_request_id::text,0));
 if exists(select from public.command_results where actor_id=auth.uid() and request_id=p_request_id) then
  return public.app_command_before_calendar(p_action,p_payload,p_request_id);
 end if;
 if p_action='booking.request' then
  perform public.hostel_date(p_payload->>'preferred_date',current_date+1,latest,'Choose tomorrow or a later move-in date.');
 elsif p_action='profile.update' then
  perform public.hostel_date(p_payload->>'birth_date',earliest,(current_date-interval '16 years')::date,'Residents must be at least 16 years old.');
 elsif p_action in ('payment.submit','expense.pay') then
  d:=public.hostel_date(p_payload->>'paid_on',earliest,current_date,'Payment dates cannot be in the future.');
 elsif p_action='expense.create' then
  perform public.hostel_date(p_payload->>'incurred_on',earliest,current_date,'Expenses cannot be in the future.');
 elsif p_action='charge.create' then
  if kind in ('opening_rent','opening_deposit') then
   d:=public.hostel_date(p_payload->>'due_on',earliest,current_date,'Opening balances cannot be dated in the future.');
  else
   perform public.hostel_date(p_payload->>'due_on',current_date,latest,'Choose today or a later due date.');
  end if;
 elsif p_action='retention.hold' then
  perform public.hostel_date(p_payload->>'until_date',current_date,latest,'A hold must end today or later.');
 elsif p_action='record.create' and kind in ('task','guest','leave') then
  t:=public.hostel_instant(details->>(case kind when 'task' then 'due_at' when 'guest' then 'expected_departure' else 'departure' end));
  perform public.require_true(t>now(),'VALIDATION: choose a future time in IST.');
  if kind='leave' then
   perform public.require_true(public.hostel_instant(details->>'return')>t,'VALIDATION: return must be after departure.');
  end if;
 end if;

 -- Run permission and state checks before looking up related private data.
 -- Any failed dependency rolls back all changes, including notifications.
 result:=public.app_command_before_calendar(p_action,p_payload,p_request_id);
 if p_action in ('booking.approve','profile.verify_identity','stay.check_in','expense.pay','record.transition','laundry.cancel','laundry.block') then
  cid:=(p_payload->>'id')::uuid;
 end if;
 if p_action='booking.approve' then
  select preferred_date into d from public.bookings where id=cid;
  d:=public.hostel_date(coalesce(p_payload->>'arrival_on',to_char(d,'YYYY-MM-DD')),current_date,current_date+2,
   'Confirm arrival within the 48-hour reservation window.');
  update public.bookings set arrival_on=d where id=cid;
 elsif p_action='profile.verify_identity' and p_payload->>'status'='verified' then
  perform public.require_true((select verified_birth_date between earliest and (current_date-interval '16 years')::date
    from public.profiles where id=cid),'VALIDATION: minimum resident age is 16.');
 elsif p_action='stay.check_in' then
  perform public.require_true((select p.verified_birth_date between earliest and (current_date-interval '16 years')::date
    from public.stays s join public.profiles p on p.id=s.resident_id where s.id=cid),'VALIDATION: minimum resident age is 16.');
 elsif p_action='charge.create' and kind='opening_deposit' then
  update public.adjustments set effective_on=d where id=(result->>'id')::uuid;
 elsif p_action='expense.pay' then
  perform public.require_true(d>=(select incurred_on from public.expenses where id=cid),'VALIDATION: payment cannot precede the expense.');
 elsif p_action='record.transition' then
  select * into rec from public.records where id=cid;
  if rec.kind='task' and rec.status='completed' then
   t:=public.hostel_instant(p_payload->>'actual_at');
   -- A missed recurring task can be generated after its due time.
   perform public.require_true(t between date_trunc('minute',least(rec.created_at,(rec.details->>'due_at')::timestamptz)) and now(),
    'VALIDATION: choose a completion time between task creation and now.');
  elsif rec.kind='leave' and rec.status in ('approved','departed') then
   perform public.require_true((rec.details->>(case rec.status when 'approved' then 'departure' else 'return' end))::timestamptz>now(),
    'VALIDATION: the requested leave time has passed.');
  end if;
 elsif p_action in ('laundry.cancel','laundry.block') then
  if p_action='laundry.cancel' then
   select slot_id into cid from public.laundry_reservations where id=cid;
  end if;
  perform public.require_true((select starts_at>now() from public.laundry_slots where id=cid),'VALIDATION: this slot has started.');
 end if;
 return result;
end $$;
revoke all on function public.app_command(text,jsonb,uuid) from public,anon;
grant execute on function public.app_command(text,jsonb,uuid) to authenticated;

-- Public applications and staff referrals share the same entry point.
alter function public.submit_application(jsonb,uuid,text) rename to submit_application_before_calendar;
revoke all on function public.submit_application_before_calendar(jsonb,uuid,text) from public,anon,authenticated,service_role;
create function public.submit_application(p jsonb,actor uuid,source_key text) returns jsonb
language plpgsql security definer set search_path=public,pg_temp set timezone='Asia/Kolkata' as $$
begin
 perform public.hostel_date(p->>'preferred_date',current_date+1,date '2100-12-31','Choose tomorrow or a later move-in date.');
 return public.submit_application_before_calendar(p,actor,source_key);
end $$;
revoke all on function public.submit_application(jsonb,uuid,text) from public,anon,authenticated;
grant execute on function public.submit_application(jsonb,uuid,text) to service_role;

create or replace function public.activate_admission() returns trigger language plpgsql security definer set search_path=public,pg_temp set timezone='Asia/Kolkata' as $$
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
  values(new.id,a.property_id,greatest(a.preferred_date,current_date+1),concat_ws(' · ',nullif(a.room_type,''),nullif(a.note,''))) returning id into booking;
 update public.applications set status='activated',updated_at=now(),booking_id=booking,deadline=null,response_token=null where id=a.id;
 if a.preferred_date<=current_date then
  perform public.emit_event(new.id,'Please confirm your move-in date',
    'Your original date has passed or is today. The new request starts tomorrow. Contact your manager to confirm arrival.',booking);
 end if;
 perform public.notify_staff(a.property_id,false,'Bed request ready',booking);
 insert into public.audit_events(actor_id,action,record_id) values(new.id,'admission.activated',a.id);
 return new;
end $$;

alter function public.report_summary(date,date,uuid) rename to report_summary_before_calendar;
revoke all on function public.report_summary_before_calendar(date,date,uuid) from public,anon,authenticated;
create function public.report_summary(p_from date,p_to date,p_property uuid default null) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp set timezone='Asia/Kolkata' as $$
begin
 perform public.require_true(p_from>=date '2020-01-01' and p_to<=current_date and p_from<=p_to and p_to-p_from<=730,
   'VALIDATION: choose dates from 2020 through today, at most 730 days apart.');
 return public.report_summary_before_calendar(p_from,p_to,p_property);
end $$;
revoke all on function public.report_summary(date,date,uuid) from public,anon;
grant execute on function public.report_summary(date,date,uuid) to authenticated;

alter function public.report_activity(date,date,uuid) rename to report_activity_before_calendar;
revoke all on function public.report_activity_before_calendar(date,date,uuid) from public,anon,authenticated;
create function public.report_activity(p_from date,p_to date,p_property uuid default null) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp set timezone='Asia/Kolkata' as $$
begin
 perform public.require_true(p_from>=date '2020-01-01' and p_to<=current_date and p_from<=p_to and p_to-p_from<=730,
   'VALIDATION: choose dates from 2020 through today, at most 730 days apart.');
 return public.report_activity_before_calendar(p_from,p_to,p_property);
end $$;
revoke all on function public.report_activity(date,date,uuid) from public,anon;
grant execute on function public.report_activity(date,date,uuid) to authenticated;

-- Expiry checks also run outside the app command, including scheduled jobs.
alter function public.configure_hold(jsonb) set timezone='Asia/Kolkata';
alter function public.begin_account_deletion_before_profile(uuid,text) set timezone='Asia/Kolkata';
alter function public.expired_media_batch() set timezone='Asia/Kolkata';
alter function public.run_retention_redaction() set timezone='Asia/Kolkata';
alter function public.authorize_media_removal(uuid,text) set timezone='Asia/Kolkata';
alter function public.process_admissions() set timezone='Asia/Kolkata';
notify pgrst,'reload schema';

COMMIT;
