// Offline security regressions: dummy identities and in-memory PostgreSQL only.
import {PGlite} from '@electric-sql/pglite';
import {readFile, readdir} from 'node:fs/promises';
import assert from 'node:assert/strict';

const db = new PGlite();
const resident = '00000000-0000-4000-a000-000000000001';
const manager = '00000000-0000-4000-a000-000000000002';
const property = '10000000-0000-4000-a000-000000000001';
const attachment = '20000000-0000-4000-a000-000000000001';
async function as(user) {
  await db.exec('reset role');
  await db.query("select set_config('request.jwt.claims',$1,false)", [JSON.stringify({sub:user,aal:'aal1'})]);
  await db.exec('set role authenticated');
}
async function reserve(bytes) {
  return db.query("select reserve_attachment('identity',$1,$2)", [resident,bytes]);
}
try {
  await db.exec(`create role anon; create role authenticated; create role service_role;
    create schema auth; create table auth.users(id uuid primary key,email_confirmed_at timestamptz);
    create function auth.jwt() returns jsonb language sql stable as $$
      select coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb $$;
    create function auth.uid() returns uuid language sql stable as $$ select nullif(auth.jwt()->>'sub','')::uuid $$;
    grant usage on schema public,auth to authenticated; grant execute on all functions in schema auth to authenticated;`);
  for (const file of (await readdir('supabase/migrations')).filter(f=>f.endsWith('.sql')&&!f.includes('platform')).sort()) {
    await db.exec(await readFile(`supabase/migrations/${file}`,'utf8'));
  }
  await db.query("insert into properties(id,name) values($1,'Fixture house')", [property]);
  for (const [id,role] of [[resident,'resident'],[manager,'manager']]) {
    await db.query('insert into auth.users values($1,now())',[id]);
    await db.query(`insert into profiles(id,full_name,email,role,property_id,monthly_rent)
      values($1,'Fixture person',$2,$3,$4,750000)`,[id,`${role}@test.example`,role,property]);
  }
  await db.query('insert into manager_properties values($1,$2)',[manager,property]);

  if (!process.argv[2] || process.argv[2]==='quota') {
    // Metadata only: no images, physical storage allocation, or network requests.
    await db.query(`insert into attachments(owner_id,property_id,purpose,parent_id,object_path,bytes,status)
      select $1,$2,'record',$1,'fixture/'||g||'.jpg',250000,'complete' from generate_series(1,3599) g`,[manager,property]);
    await db.query(`insert into attachments(id,owner_id,property_id,purpose,parent_id,object_path,bytes,status)
      values($1,$2,$3,'identity',$2,'identity/fixture.jpg',200000,'complete')`,[attachment,resident,property]);
    await as(resident);
    await assert.rejects(()=>reserve(100000),/QUOTA_REACHED/);
    await db.query('select authorize_media_removal($1,$2)',[attachment,'Replace fixture image']);
    await assert.rejects(()=>reserve(100000),/QUOTA_REACHED/,
      'Pending physical deletion must continue consuming storage quota');
    console.log('PASS pending deletion still consumes the shared storage quota');
    await db.exec('reset role');
    await db.query("update deletion_manifest set purged_at=now() where subject_id=$1 and kind='attachment'",[attachment]);
    await as(resident);
    await reserve(100000);
    await assert.rejects(()=>db.query("select reserve_attachment('identity',$1,1000)",[manager]),/VALIDATION|FORBIDDEN/);
    await assert.rejects(()=>db.query("select reserve_attachment_before_profile('identity',$1,1000)",[resident]),/permission/);
    console.log('PASS confirmed removal releases quota; ownership and private helper grants remain enforced');
    await db.exec('reset role');
  }
  if (!process.argv[2] || process.argv[2]==='restore') {
    await db.query(`insert into attachments(id,owner_id,purpose,parent_id,object_path,bytes,status,created_at)
      values($1,$2,'avatar',$2,'avatar/fixture.jpg',1000,'complete',now()-interval '2 days')`,
      ['20000000-0000-4000-a000-000000000002',resident]);
    await db.query(`update profiles set gender='female',avatar_id=null,profile_photo_id=$2,
      emergency_name='Fixture contact',emergency_phone='+12025550123' where id=$1`,
      [resident,'20000000-0000-4000-a000-000000000002']);
    await db.query("insert into deletion_manifest(subject_id,kind,reason) values($1,'profile','Fixture deletion')",[resident]);
    const suppression=await readFile('supabase/admin/restore_suppression.sql','utf8');
    await db.exec(suppression);
    await db.exec(suppression);
    await as(manager);
    const p=(await db.query('select * from profiles where id=$1',[resident])).rows[0];
    assert.equal(p.status,'deleted');
    for (const key of ['gender','avatar_id','profile_photo_id']) assert.equal(p[key],null,`${key} must be erased after restore`);
    for (const key of ['emergency_name','emergency_phone']) assert.equal(p[key],'',`${key} must be erased after restore`);
    assert.equal(p.monthly_rent,750000,'Retained financial references must survive suppression');
    await db.exec('reset role');
    assert.equal((await db.query('select count(*)::int n from deletion_jobs')).rows[0].n,1);
    assert.equal((await db.query("select count(*)::int n from expired_media_batch() where purpose='avatar'")).rows[0].n,1);
    console.log('PASS repeated restore suppression erases newer personal fields and releases the old avatar for cleanup');
    console.log('PASS financial references and one idempotent Auth-deletion job are preserved');
  }
} catch(error) {
  console.error('SECURITY REGRESSION FAILED:',error.message);
  process.exitCode=1;
} finally {
  await db.close();
}
