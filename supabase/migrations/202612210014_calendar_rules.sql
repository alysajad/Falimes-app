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
