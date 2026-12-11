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
