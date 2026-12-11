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
