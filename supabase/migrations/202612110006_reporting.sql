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
