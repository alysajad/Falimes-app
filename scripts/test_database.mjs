import {PGlite} from '@electric-sql/pglite';
import {readFile,readdir} from 'node:fs/promises';
import assert from 'node:assert/strict';
const db=new PGlite();
const day=(offset=0)=>new Date(Date.now()+19800000+86400000*offset).toISOString().slice(0,10);
const instant=ms=>new Date(Date.now()+ms).toISOString();
const ids={admin:'00000000-0000-4000-a000-000000000001',manager:'00000000-0000-4000-a000-000000000002',resident:'00000000-0000-4000-a000-000000000003',other:'00000000-0000-4000-a000-000000000004',p1:'10000000-0000-4000-a000-000000000001',p2:'10000000-0000-4000-a000-000000000002'};
let passed=0;
async function as(who,aal='aal1'){await db.exec('reset role');await db.query("select set_config('request.jwt.claims',$1,false)",[JSON.stringify({sub:ids[who],aal})]);await db.exec('set role authenticated');}
async function cmd(action,payload={},key=crypto.randomUUID()){return (await db.query('select public.app_command($1,$2::jsonb,$3::uuid) result',[action,JSON.stringify(payload),key])).rows[0].result;}
async function denies(label,fn,pattern=/FORBIDDEN|VALIDATION|CONFLICT|duplicate|permission/){try{await fn();throw Error(`${label}: unexpectedly allowed`);}catch(e){assert.match(e.message,pattern,label);passed++;}}
async function check(label,fn){await fn();passed++;console.log('PASS',label);}
try{
 await db.exec(`create role anon; create role authenticated; create role service_role; create schema auth;
 create table auth.users(id uuid primary key,email_confirmed_at timestamptz);
 create function auth.jwt() returns jsonb language sql stable as $$ select coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb $$;
 create function auth.uid() returns uuid language sql stable as $$ select nullif(auth.jwt()->>'sub','')::uuid $$;
 grant usage on schema public,auth to authenticated; grant execute on all functions in schema auth to authenticated;`);
 for(const file of (await readdir('supabase/migrations')).filter(x=>x.endsWith('.sql')&&!x.includes('platform')).sort()){
  await db.exec(await readFile(`supabase/migrations/${file}`,'utf8'));console.log('MIGRATION',file);
 }
 await db.query(`insert into public.properties(id,name,upi_id,payee) values($1,'Garden House','garden@upi','Falimees'),($2,'Lake House','lake@upi','Falimees')`,[ids.p1,ids.p2]);
 for(const [role,key,prop] of [['admin','admin',null],['manager','manager',ids.p1],['resident','resident',ids.p1],['resident','other',ids.p2]]){
  await db.query('insert into auth.users values($1,now())',[ids[key]]);
  await db.query(`insert into public.profiles(id,full_name,email,role,property_id,birth_date,verified_birth_date,identity_status,monthly_rent,emergency_contact) values($1,$2,$3,$4,$5,'2000-01-31','2000-01-31','verified',750000,'Emergency 9000000000')`,[ids[key],key,`${key}@test.example`,role,prop]);
 }
 await db.query('insert into public.manager_properties values($1,$2)',[ids.manager,ids.p1]);
 await as('resident');
 await check('resident RLS isolates profiles and properties',async()=>{assert.equal((await db.query('select * from public.profiles')).rows.length,1);assert.equal((await db.query('select * from public.properties')).rows.length,1);});
 const profilePayload={full_name:'Resident',phone:'+44 7700 900123',address:'Address',birth_date:'2000-01-31',emergency_name:'Family',emergency_phone:'+1 (202) 555-0123',emergency_contact:'Family · +12025550123',guardian_name:'',guardian_phone:'',gender:'male',avatar_id:'man',profile_photo_id:null};
 await check('profile persists gender, avatar and normalized international numbers',async()=>{
  await cmd('profile.update',profilePayload);
  const p=(await db.query('select app_snapshot() d')).rows[0].d.profile;
  assert.equal(p.gender,'male');assert.equal(p.avatar_id,'man');assert.equal(p.phone,'+447700900123');assert.equal(p.emergency_phone,'+12025550123');
 });
 await check('all six additional avatars can be saved',async()=>{
  for(const avatar_id of ['woman_bun','woman_bob','man_curls','man_beard','neutral_crop','neutral_wrap']) {
   await cmd('profile.update',{...profilePayload,avatar_id});
   assert.equal((await db.query('select app_snapshot() d')).rows[0].d.profile.avatar_id,avatar_id);
  }
 });
 await denies('profile rejects local phone without country code',()=>cmd('profile.update',{...profilePayload,phone:'9876543210'}));
 await denies('profile rejects invalid emergency number',()=>cmd('profile.update',{...profilePayload,emergency_phone:'+0abc'}));
 await denies('profile validates optional guardian number when supplied',()=>cmd('profile.update',{...profilePayload,guardian_name:'Parent',guardian_phone:'123'}));
 await denies('profile rejects unknown gender or avatar',()=>cmd('profile.update',{...profilePayload,avatar_id:'../../identity'}));
 await denies('profile cannot bypass validation through old RPC',()=>db.query('select app_command_before_profile($1,$2::jsonb,$3::uuid)',['profile.update',JSON.stringify(profilePayload),crypto.randomUUID()]));
 await denies('photo upload cannot target another resident',()=>db.query("select reserve_attachment('avatar',$1,1000)",[ids.other]));
 await denies('photo upload is size bounded',()=>db.query("select reserve_attachment('avatar',$1,150001)",[ids.resident]));
 const photo=(await db.query("select reserve_attachment('avatar',$1,1000) r",[ids.resident])).rows[0].r.id;
 await denies('cannot select an incomplete photo',()=>cmd('profile.update',{...profilePayload,avatar_id:null,profile_photo_id:photo}));
 await db.exec('reset role');await db.query("update attachments set status='complete' where id=$1",[photo]);
 await as('resident');
 const photoPayload={...profilePayload,avatar_id:null,profile_photo_id:photo}; const photoRequest=crypto.randomUUID();
 await cmd('profile.update',photoPayload,photoRequest);
 await check('resident can read their selected private photo',async()=>assert.match((await db.query('select authorize_attachment($1) r',[photo])).rows[0].r.path,/^avatar\//));
 await as('manager');await denies('manager cannot read a resident profile photo',()=>db.query('select authorize_attachment($1)',[photo]));
 await as('other');await denies('resident cannot select another resident photo',()=>cmd('profile.update',{...photoPayload,birth_date:'2000-01-31'}));
 await as('resident');await cmd('profile.update',{...profilePayload,avatar_id:'neutral'});
 await cmd('profile.update',photoPayload,photoRequest);
 await check('profile retry cannot revert a newer avatar selection',async()=>assert.equal((await db.query('select app_snapshot() d')).rows[0].d.profile.avatar_id,'neutral'));
 await denies('replaced photo becomes unreadable',()=>db.query('select authorize_attachment($1)',[photo]));
 await check('replaced photo enters deletion manifest',async()=>{await db.exec('reset role');assert.equal((await db.query("select count(*)::int n from deletion_manifest where subject_id=$1 and kind='attachment'",[photo])).rows[0].n,1);await as('resident');});
 await denies('resident cannot edit role directly',()=>db.query("update public.profiles set role='admin' where id=$1",[ids.resident]));
 await denies('resident cannot create property',()=>cmd('property.save',{name:'Intrusion'}));
 await as('admin'); await denies('admin needs MFA',()=>cmd('property.save',{name:'Intrusion'}));
 await as('admin','aal2');
 const bed=(await cmd('bed.create',{property_id:ids.p1,room:'101',label:'A'})).id;
 await db.exec('reset role');
 await check('anniversary clamps and preserves original day',async()=>{const r=await db.query("select billing_day('2024-01-31','2024-02-01')::text feb,billing_day('2024-01-31','2024-03-01')::text mar");assert.equal(r.rows[0].feb,'2024-02-29');assert.equal(r.rows[0].mar,'2024-03-31');});
 await as('resident');
 for(const preferred_date of [day(-1),day(),'infinity','2101-01-01','31/12/2099','2099-02-29']) {
  await denies('invalid move-in '+preferred_date,()=>cmd('booking.request',{preferred_date}),/VALIDATION/);
 }
 await denies('cannot bypass calendar checks',()=>db.query("select app_command_before_calendar('booking.request','{}',$1)",[crypto.randomUUID()]),/permission/);
 await denies('minimum age',()=>cmd('profile.update',{...profilePayload,birth_date:day(-4000)}),/16 years/);
 const booking=(await cmd('booking.request',{preferred_date:day(1)})).id;
 await as('manager');
 for(const arrival_on of [day(-1),day(3)]) await denies('outside reservation dates',()=>cmd('booking.approve',{id:booking,bed_id:bed,arrival_on}),/48-hour/);
 await cmd('booking.approve',{id:booking,bed_id:bed});
 let snap=(await db.query('select app_snapshot() data')).rows[0].data;
 assert.equal(snap.bookings.find(b=>b.id===booking).arrival_on,day(1));
 const stay=snap.stays[0].id;
 await cmd('stay.check_in',{id:stay});
 await check('check-in produces one initial rent',async()=>{assert.equal((await db.query('select * from public.charges')).rows.length,1);});
 await as('admin','aal2');await cmd('billing.run');await cmd('billing.run');
 await check('billing reruns are idempotent',async()=>assert.equal((await db.query('select * from public.charges')).rows.length,1));
 await as('resident'); snap=(await db.query('select app_snapshot() data')).rows[0].data;
 const charge=snap.charges[0].id;const requestId=crypto.randomUUID();
 const paymentPayload={charge_id:charge,amount:250000,reference:'1234567890',paid_on:day(),payer:'Parent'};
 await denies('future payment',()=>cmd('payment.submit',{...paymentPayload,paid_on:day(1)}),/future/);
 await denies('past departure',()=>cmd('record.create',{kind:'leave',details:{departure:instant(-10000),return:instant(3600000)}}),/future/);
 await denies('unordered leave',()=>cmd('record.create',{kind:'leave',details:{departure:instant(7200000),return:instant(3600000)}}),/after departure/);
 const pay=(await cmd('payment.submit',paymentPayload,requestId)).id;
 await check('payment retry returns same result',async()=>assert.equal((await cmd('payment.submit',paymentPayload,requestId)).id,pay));
 await denies('idempotency payload cannot change',()=>cmd('payment.submit',{...paymentPayload,amount:100000},requestId));
 await denies('duplicate UPI reference rejected',()=>cmd('payment.submit',paymentPayload));
 await as('manager'); await cmd('payment.review',{id:pay,status:'awaiting_admin',note:'Evidence reviewed'});
 await denies('manager cannot finalize payment',()=>cmd('payment.decide',{id:pay,status:'verified',bank_confirmed:true,note:'bank checked'}));
 await check('manager review leaves dues unchanged',async()=>assert.equal((await db.query('select app_snapshot() data')).rows[0].data.charges[0].balance,750000));
 await as('admin','aal2');await cmd('payment.decide',{id:pay,status:'verified',bank_confirmed:true,note:'Bank statement checked'});
 await check('verified partial payment reduces dues once',async()=>assert.equal((await db.query('select app_snapshot() data')).rows[0].data.charges[0].balance,500000));
 await denies('double approval rejected',()=>cmd('payment.decide',{id:pay,status:'verified',bank_confirmed:true,note:'again'}));
 await cmd('payment.reverse',{id:pay,note:'Recorded duplicate bank entry'});
 await check('reversal restores outstanding balance',async()=>assert.equal((await db.query('select app_snapshot() data')).rows[0].data.charges[0].balance,750000));
 const fee={resident_id:ids.resident,label:'Balance',amount:10000};
 await denies('past fee',()=>cmd('charge.create',{...fee,kind:'fee',due_on:day(-1)}),/due date/);
 await denies('future opening balance',()=>cmd('charge.create',{...fee,kind:'opening_rent',due_on:day(1)}),/future/);
 await denies('future expense',()=>cmd('expense.create',{kind:'expense',incurred_on:day(1)}),/future/);
 await denies('expired hold',()=>cmd('retention.hold',{id:ids.resident,until_date:day(-1)}),/hold must/);
 const opening=(await cmd('charge.create',{...fee,kind:'opening_deposit',due_on:day(-2)})).id;
 await check('opening deposit keeps its effective date',async()=>assert.equal((await db.query('select effective_on::text as day from adjustments where id=$1',[opening])).rows[0].day,day(-2)));
 const salary=(await cmd('expense.create',{property_id:ids.p1,kind:'salary',title:'Monthly pay',category:'Salary',amount:2000000,incurred_on:day(-1),payee:'Staff'})).id;
 await cmd('expense.decide',{id:salary,status:'approved',note:'Checked'});
 const payout={id:salary,amount:10000,reference:'PAY123'};
 await denies('payment precedes expense',()=>cmd('expense.pay',{...payout,paid_on:day(-2)}),/precede/);
 await cmd('expense.pay',{...payout,paid_on:day(-1)});
 await as('manager');
 for(const report of ['report_summary','report_activity','report_export']){
  for(const range of [[day(),day(1)],[day(-731),day()],[day(),day(-1)]]) {
   await denies('invalid range '+report,()=>db.query('select '+report+'($1,$2)',range),/730 days/);
  }
 }
 await check('manager cannot read salaries or their totals',async()=>{assert.equal((await db.query('select * from public.expenses where id=$1',[salary])).rows.length,0);const r=(await db.query("select report_summary(current_date-30,current_date) data")).rows[0].data;assert.equal(r[0].salaries_paid,null);});
 await denies('manager cannot create salary',()=>cmd('expense.create',{property_id:ids.p1,kind:'salary',title:'Pay',category:'salary',amount:1000,incurred_on:day(-1)}));
 await as('resident');
 const ticket=(await cmd('record.create',{kind:'ticket',title:'Private concern',admin_only:true,details:{body:'For administration only'}})).id;
 await as('manager');await check('management complaint is hidden from manager',async()=>assert.equal((await db.query('select * from public.records where id=$1',[ticket])).rows.length,0));
 await denies('manager cannot reply to hidden complaint',()=>cmd('record.message',{id:ticket,body:'Unauthorized'}));
 await as('admin','aal2');await cmd('machine.create',{property_id:ids.p1,name:'Machine 1'});
 await as('resident');snap=(await db.query('select app_snapshot() data')).rows[0].data;const slot=snap.slots.find(s=>s.available).id;
 await db.exec('reset role');
 await check('laundry uses IST calendar days, including midnight boundaries',async()=>{
  const r=(await db.query("select laundry_bookable_at('2026-12-12 18:29:00+00','2026-12-11 18:00:00+00') tomorrow, laundry_bookable_at('2026-12-12 18:30:00+00','2026-12-11 18:00:00+00') too_late, laundry_bookable_at('2026-12-11 18:00:00+00','2026-12-11 18:00:00+00') started")).rows[0];
  assert.equal(r.tomorrow,true);assert.equal(r.too_late,false);assert.equal(r.started,false);
 });
 const distant=crypto.randomUUID();
 await db.query("insert into public.laundry_slots(id,machine_id,property_id,starts_at,ends_at) select $1,machine_id,property_id,((now() at time zone 'Asia/Kolkata')::date+2+time '10:00') at time zone 'Asia/Kolkata',((now() at time zone 'Asia/Kolkata')::date+2+time '11:00') at time zone 'Asia/Kolkata' from public.laundry_slots where id=$2",[distant,slot]);
 await as('resident');
 await denies('server rejects a booking after tomorrow',()=>cmd('laundry.reserve',{id:distant}));
 await check('schedule excludes unbooked hours beyond tomorrow',async()=>assert.equal((await db.query('select app_snapshot() d')).rows[0].d.slots.some(s=>s.id===distant),false));
 const reservation=(await cmd('laundry.reserve',{id:slot})).id;await denies('slot double reservation prevented',()=>cmd('laundry.reserve',{id:slot}));
 await as('admin','aal2');await denies('last admin cannot be suspended',()=>cmd('profile.access',{id:ids.admin,status:'suspended'}));
 await db.exec('reset role');
 await db.query("update laundry_slots set starts_at=now()-interval '5 minutes',ends_at=now()+interval '55 minutes' where id=$1",[slot]);
 await as('manager');
 await denies('staff cannot cancel started laundry',()=>cmd('laundry.cancel',{id:reservation,note:'Maintenance'}),/slot has started/);
 await denies('staff cannot block started laundry',()=>cmd('laundry.block',{id:slot,note:'Maintenance'}),/slot has started/);
 // Recurrence uses dated occurrences and catches up without duplicates.
 await as('manager');
 await denies('past guest departure',()=>cmd('record.create',{kind:'guest',details:{expected_departure:instant(-60000)}}),/future/);
 await denies('past task',()=>cmd('record.create',{kind:'task',details:{due_at:instant(-60000)}}),/future/);
 await denies('ambiguous timestamp',()=>cmd('record.create',{kind:'task',details:{due_at:'2099-01-01T00:00:00'}}),/timezone/);
 const task=(await cmd('record.create',{kind:'task',property_id:ids.p1,title:'Toilet cleaning',details:{category:'Toilet cleaning',area:'Floor 1',due_at:instant(3600000)}})).id;
 await cmd('task.repeat',{id:task,cadence_days:1});
 await db.exec('reset role');
 await db.query("update task_templates set next_due=now()-interval '1 day' where source_id=$1",[task]);
 await as('admin','aal2'); await cmd('billing.run');
 const taskCount=(await db.query("select count(*)::int n from public.records where kind='task'")).rows[0].n;
 await cmd('billing.run');
 await check('recurring tasks are dated and idempotent',async()=>{assert.ok(taskCount>=2);assert.equal((await db.query("select count(*)::int n from public.records where kind='task'")).rows[0].n,taskCount);});
 await as('manager');
 for(const actual_at of [instant(-3600000),instant(3600000)]) await denies('invalid task completion',()=>cmd('record.transition',{id:task,version:1,status:'completed',worker:'Worker 1',checklist:'Done',actual_at}),/VALIDATION/);
 await cmd('record.transition',{id:task,version:1,status:'completed',worker:'Worker 1',checklist:'Toilets cleaned; waste removed',actual_at:instant(0),note:'Round complete'});
 await check('task records actual completion and entry separately',async()=>{const r=(await db.query('select details from public.records where id=$1',[task])).rows[0];assert.ok(r.details.actual_at&&r.details.completed_at);});
 await as('resident');
 await denies('resident cannot read task worker details',()=>cmd('task.repeat',{id:task,cadence_days:7}));
 await denies('verified birth date cannot be rewritten',()=>cmd('profile.update',{full_name:'Resident',phone:'1234567890',address:'Address',birth_date:'2015-01-01',emergency_contact:'Office'}));
 await denies('verified ID cannot be overwritten',()=>db.query("select reserve_attachment('identity',$1,100000)",[ids.resident]));
 const rating=(await cmd('record.create',{kind:'rating',title:'Weekly',details:{score:5,body:'Thank you'}})).id;
 await as('manager'); await check('rating author and small sample stay hidden',async()=>{assert.equal((await db.query('select * from public.records where id=$1',[rating])).rows.length,0);assert.equal((await db.query('select app_snapshot() d')).rows[0].d.ratings.length,0);});
 await check('paged finance access does not expose salaries',async()=>assert.equal((await db.query("select entity_page('expenses',0) d")).rows[0].d.some(x=>x.kind==='salary'),false));
 await check('manager activity report excludes staff identities',async()=>assert.equal((await db.query("select report_activity(current_date-30,current_date) d")).rows[0].d.managers.length,0));
 // The following periods are test fixtures, never production defaults.
 const policy={approved:true,approval_reference:'TEST fixture only',applicant_days:30,operations_days:90,payment_proof_days:90,financial_days:365,audit_days:365,backup_days:30};
 await denies('manager cannot configure retention',()=>cmd('retention.configure',policy));
 await as('admin','aal2'); await cmd('retention.configure',policy);
 await check('retention records approving administrator',async()=>assert.equal((await db.query('select operations_status() d')).rows[0].d.policy.approved_by,ids.admin));
 await cmd('profile.rent',{id:ids.resident,amount:900000,deposit:0});
 await check('rent change starts on a future anniversary',async()=>{const p=(await db.query('select * from public.profiles where id=$1',[ids.resident])).rows[0];assert.equal(p.monthly_rent,750000);assert.equal(p.next_rent,900000);assert.ok(new Date(p.next_rent_effective)>new Date());});
 await as('manager');
 const staffDeletePayload={kind:'deletion',title:'Delete account',details:{body:'Please remove my staff account'}};
 const staffDeleteKey=crypto.randomUUID();
 const staffDeletion=(await cmd('record.create',staffDeletePayload,staffDeleteKey)).id;
 await check('manager can submit and read only their own deletion request',async()=>{
  const r=(await db.query('select * from public.records where id=$1',[staffDeletion])).rows[0];
  assert.equal(r.resident_id,ids.manager); assert.equal(r.created_by,ids.manager); assert.equal(r.admin_only,true);
 });
 await check('deletion retries and repeated submissions reuse the request',async()=>{
  assert.equal((await cmd('record.create',staffDeletePayload,staffDeleteKey)).id,staffDeletion);
  assert.equal((await cmd('record.create',staffDeletePayload)).id,staffDeletion);
 });
 await denies('deletion retry cannot change payload',()=>cmd('record.create',{...staffDeletePayload,title:'Changed'},staffDeleteKey));
 await denies('staff cannot request deletion of another user',()=>cmd('record.create',{...staffDeletePayload,resident_id:ids.other}));
 await denies('manager cannot execute account erasure',()=>db.query('select begin_account_deletion($1,$2)',[staffDeletion,'Not authorized']));
 await denies('private pre-deletion command cannot be called directly',()=>db.query('select app_command_before_deletion($1,$2::jsonb,$3::uuid)',['record.create',JSON.stringify(staffDeletePayload),crypto.randomUUID()]));
 await as('other');
 await check('other residents cannot read staff deletion requests',async()=>assert.equal((await db.query('select * from public.records where id=$1',[staffDeletion])).rows.length,0));
 await as('admin'); await denies('admin deletion requires MFA',()=>cmd('record.create',staffDeletePayload));
 await as('admin','aal2');
 const adminDeletion=(await cmd('record.create',staffDeletePayload)).id;
 await denies('last administrator can request but must hand over before erasure',()=>db.query('select begin_account_deletion($1,$2)',[adminDeletion,'Identity checked; retained ledger explained']));
 await as('manager');
 await check('manager cannot read administrator deletion request',async()=>assert.equal((await db.query('select * from public.records where id=$1',[adminDeletion])).rows.length,0));
 await as('resident'); const deletion=(await cmd('record.create',{kind:'deletion',title:'Delete my account',details:{body:'Please delete'}})).id;
 await as('admin','aal2');
 await denies('active stay must be checked out before erasure',()=>db.query('select begin_account_deletion($1,$2)',[deletion,'Identity checked; retained ledger explained']));
 await cmd('stay.check_out',{id:stay,note:'Final checkout; outstanding retained'});
 await cmd('retention.hold',{id:ids.resident,until_date:'2099-01-01',note:'Test client-authorized hold'});
 await denies('retention hold blocks account erasure',()=>db.query('select begin_account_deletion($1,$2)',[deletion,'Identity checked; retained ledger explained']));
 await db.exec('reset role');await db.query('delete from public.retention_holds where subject_id=$1',[ids.resident]);
 const imageId=crypto.randomUUID();
 await db.query("insert into public.attachments(id,owner_id,property_id,purpose,parent_id,object_path,bytes,status) values($1,$2,$3,'identity',$2,'identity/test.jpg',100000,'complete')",[imageId,ids.resident,ids.p1]);
 await db.query("update public.profiles set billing_end=current_date-91 where id=$1",[ids.resident]);
 await check('identity expires 90 days after final checkout',async()=>assert.equal((await db.query('select * from expired_media_batch()')).rows.length,1));
 await db.exec('reset role');
 const portrait=crypto.randomUUID(),pendingPortrait=crypto.randomUUID();
 for(const [id,status] of [[portrait,'complete'],[pendingPortrait,'reserved']]) {
  await db.query("insert into public.attachments(id,owner_id,purpose,parent_id,object_path,bytes,status) values($1,$2,'avatar',$2,$3,1000,$4)",[id,ids.resident,'avatar/'+id+'.jpg',status]);
 }
 await db.query('update public.profiles set profile_photo_id=$2,avatar_id=null where id=$1',[ids.resident,portrait]);
 await as('admin','aal2');
 await db.query('select begin_account_deletion($1,$2)',[deletion,'Identity checked; retained ledger explained']);
 await check('erasure anonymizes profile and preserves outstanding ledger',async()=>{const p=(await db.query('select * from public.profiles where id=$1',[ids.resident])).rows[0];assert.equal(p.status,'deleted');assert.equal(p.full_name,'Deleted resident');assert.equal((await db.query('select * from public.charges where id=$1',[charge])).rows.length,1);});
 await check('deletion immediately revokes completed and interrupted portraits and queues physical removal',async()=>{
  assert.equal((await db.query('select * from public.attachments where id=$1',[portrait])).rows.length,0);
  await db.exec('reset role');
  for(const id of [portrait,pendingPortrait]) {
   assert.equal((await db.query('select status from public.attachments where id=$1',[id])).rows[0].status,'deleted');
   assert.equal((await db.query("select count(*)::int n from public.deletion_manifest where subject_id=$1 and kind='attachment' and purged_at is null",[id])).rows[0].n,1);
  }
  assert.equal((await db.query('select profile_photo_id from public.profiles where id=$1',[ids.resident])).rows[0].profile_photo_id,null);
  await as('admin','aal2');
 });
 await as('resident');await denies('erased account loses API access immediately',()=>db.query('select app_snapshot()'));
 await as('admin','aal2');
 // A minor cannot check in or take leave without staff-recorded guardian consent.
 const minorBed=(await cmd('bed.create',{property_id:ids.p2,room:'201',label:'B'})).id;
 await db.exec('reset role');
 await db.query("update public.profiles set birth_date=current_date-interval '16 years',verified_birth_date=current_date-interval '16 years',guardian_name='Guardian',guardian_phone='9000000000' where id=$1",[ids.other]);
 await as('other');const minorBooking=(await cmd('booking.request',{preferred_date:day(1)})).id;
 await as('admin','aal2');await cmd('booking.approve',{id:minorBooking,bed_id:minorBed});
 const minorStay=(await db.query('select id from public.stays where booking_id=$1',[minorBooking])).rows[0].id;
 await denies('minor check-in requires verified guardian',()=>cmd('stay.check_in',{id:minorStay}));
 await cmd('profile.verify_guardian',{id:ids.other,note:'Guardian call confirmation'});
 await cmd('stay.check_in',{id:minorStay});
 await as('other');const leave=(await cmd('record.create',{kind:'leave',title:'Family visit',details:{departure:new Date(Date.now()+10800000).toISOString(),return:new Date(Date.now()+18000000).toISOString(),reason:'Family visit'}})).id;
 await as('admin','aal2');await denies('minor leave needs a separate guardian confirmation',()=>cmd('record.transition',{id:leave,version:1,status:'approved',note:'Approved'}));
 await cmd('record.transition',{id:leave,version:1,status:'approved',note:'Approved',guardian_confirmation:'Guardian call for this leave'});
 await check('minor leave records its own consent evidence',async()=>{const r=(await db.query('select details from public.records where id=$1',[leave])).rows[0];assert.ok(r.details.guardian_confirmation);});
 await db.exec('reset role');
 await db.query("update records set details=details||jsonb_build_object('departure',now()-interval '1 day','return',now()-interval '1 minute') where id=$1",[leave]);
 await as('admin','aal2');
 await denies('cannot depart after planned return',()=>cmd('record.transition',{id:leave,version:2,status:'departed',note:'Leaving'}),/time has passed/);
 await db.exec('reset role');
 await db.query("update records set status='submitted' where id=$1",[leave]);
 await as('admin','aal2');
 await denies('cannot approve past leave',()=>cmd('record.transition',{id:leave,version:2,status:'approved',note:'Approved',guardian_confirmation:'Confirmed'}),/time has passed/);
 await cmd('manager.assign',{id:ids.manager,property_id:ids.p1,remove:true});
 await as('manager');await check('revoked assignment immediately removes data',async()=>assert.equal((await db.query('select * from public.payments')).rows.length,0));
 await as('admin','aal2');
 await check('staff erasure removes assignments and remains idempotent',async()=>{
  assert.equal((await db.query('select begin_account_deletion($1,$2) id',[staffDeletion,'Identity checked; handover and retained records explained'])).rows[0].id,ids.manager);
  assert.equal((await db.query('select begin_account_deletion($1,$2) id',[staffDeletion,'Retry after Auth failure'])).rows[0].id,ids.manager);
  const p=(await db.query('select * from public.profiles where id=$1',[ids.manager])).rows[0];
  assert.equal(p.status,'deleted'); assert.equal(p.full_name,'Deleted account');
  assert.equal((await db.query('select * from public.manager_properties where user_id=$1',[ids.manager])).rows.length,0);
 });
 await as('manager'); await denies('deleted staff cannot create more requests',()=>cmd('record.create',staffDeletePayload));
 await as('admin','aal2');
 await db.exec('reset role');
 const secondAdmin=crypto.randomUUID();
 await db.query('insert into auth.users values($1,now())',[secondAdmin]);
 await db.query("insert into public.profiles(id,full_name,email,role) values($1,'Second administrator','second-admin@test.example','admin')",[secondAdmin]);
 await as('admin','aal2');
 await check('administrator can erase own account after handover',async()=>{
  assert.equal((await db.query('select begin_account_deletion($1,$2) id',[adminDeletion,'Identity checked; successor administrator ready'])).rows[0].id,ids.admin);
 });
 await denies('erased administrator loses access',()=>db.query('select app_snapshot()'));
 console.log(`\n${passed} database checks passed. Real PostgreSQL semantics via PGlite; Supabase Auth/Storage integration requires staging validation.`);
}catch(e){console.error('DATABASE TEST FAILED:',e.message,e.detail??'',e.where??'');process.exitCode=1;}finally{await db.close();}
