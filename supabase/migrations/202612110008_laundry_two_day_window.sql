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
