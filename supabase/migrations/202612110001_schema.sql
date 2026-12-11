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
