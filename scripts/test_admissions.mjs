import assert from "node:assert/strict";
import { PGlite } from "@electric-sql/pglite";
import { readdir, readFile } from "node:fs/promises";
const db = new PGlite();
const uuid = () => crypto.randomUUID();
const [admin, manager, other, property, bed, user, outsider] = Array.from({
  length: 7,
}, uuid);
const query = async (sql, args = []) => (await db.query(sql, args)).rows[0]?.v;
async function as(id, aal = "aal1") {
  await db.exec("reset role");
  await query("select set_config('request.jwt.claims',$1,false)", [
    JSON.stringify({ sub: id, aal }),
  ]);
  await db.exec("set role " + (id ? "authenticated" : "anon"));
}
const action = (op, p = {}) =>
  query("select admission_action($1,$2) v", [op, {
    property_id: property,
    ...p,
  }]);
const desk = () => query("select admission_desk() v");
const catalogue = () => query("select hostel_catalogue() v");
const application = () => ({
  property_id: property,
  request_id: uuid(),
  full_name: "Asha Joseph",
  email: uuid() + "@test.invalid",
  phone: "+919123456789",
  preferred_date: "2099-03-02",
  consent: true,
});
const apply = (p) => query("select submit_application($1,null,'test') v", [p]);
try {
  await db.exec(
    `create role anon; create role authenticated; create role service_role;
 create schema auth; create table auth.users(id uuid primary key,email_confirmed_at timestamptz,email text,encrypted_password text);
 create function auth.jwt() returns jsonb language sql stable as $$select coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb$$;
 create function auth.uid() returns uuid language sql stable as $$select (auth.jwt()->>'sub')::uuid$$;
 grant usage on schema auth to authenticated;`,
  );
  for (
    const f of (await readdir("supabase/migrations")).filter((f) =>
      f.endsWith(".sql") && !f.includes("platform")
    ).sort()
  ) {
    await db.exec(await readFile("supabase/migrations/" + f, "utf8"));
  }
  await query(
    "insert into properties(id,name,upi_id) values($1,'Garden','secret')",
    [property],
  );
  for (
    const [id, role] of [[admin, "admin"], [manager, "manager"], [
      other,
      "manager",
    ], [outsider, "resident"]]
  ) {
    await query("insert into auth.users values($1,now())", [id]);
    await query(
      "insert into profiles(id,email,role,property_id) values($1,$2,$3,$4)",
      [id, id + "@test.invalid", role, property],
    );
  }
  await query("insert into manager_properties values($1,$2)", [
    manager,
    property,
  ]);
  await as();
  assert.deepEqual(await catalogue(), []);
  await assert.rejects(apply(application()), /permission/);
  await assert.rejects(query("select * from applications"), /permission/);
  await as(admin);
  await assert.rejects(action("listing"), /FORBIDDEN/);
  await as(admin, "aal2");
  await action("listing", {
    published: true,
    accepting: true,
    rent: 800000,
    deposit: 500000,
    rooms: "Twin",
    amenities: "Wi-Fi",
    rules: "House rules",
    description: "Garden",
    photos: "",
    map_url: "",
  });
  await as();
  assert.equal((await catalogue())[0].available, 0);
  assert.equal((await catalogue())[0].upi_id, undefined);
  await db.exec("reset role");
  const a = application(), b = application(), c = application();
  const today = await query("select (now() at time zone 'Asia/Kolkata')::date::text v");
  await assert.rejects(apply({ ...a, preferred_date: today }), /tomorrow/);
  assert.equal((await apply(a)).status, "waiting");
  assert.equal((await apply(a)).id, a.request_id);
  assert.ok((await apply({ ...a, request_id: uuid() })).error);
  await apply(b);
  await as(manager);
  await assert.rejects(action("refer", { ...c, preferred_date: today }), /tomorrow/);
  await action("refer", c);
  await assert.rejects(action("approve", { id: b.request_id }), /FORBIDDEN/);
  await db.exec("reset role");
  await query("insert into beds values($1,$2,'101','A',false)", [
    bed,
    property,
  ]);
  assert.equal((await catalogue())[0].available, 0);
  await assert.rejects(query("update beds set blocked=true"), /held/);
  await assert.rejects(
    query(
      "insert into stays(resident_id,property_id,bed_id,status) values($1,$2,$3,'active')",
      [outsider, property, bed],
    ),
    /CONFLICT/,
  );
  const token = async (p) =>
    query("select response_token v from applications where id=$1", [
      p.request_id,
    ]);
  const first = await token(a);
  await as();
  assert.equal(
    await query("select application_response($1,false) v", [first]),
    "withdrawn",
  );
  await assert.rejects(
    query("select application_response($1,true)", [first]),
    /CONFLICT/,
  );
  await db.exec("reset role");
  await db.exec(
    "update applications set deadline=now()-interval '1 minute' where status='offered'",
  );
  const mails = await query("select process_admissions() v");
  assert.equal(mails[0].application_id, c.request_id);
  const code = await token(c);
  await as();
  assert.equal(
    await query("select application_response($1,true) v", [code]),
    "confirmed",
  );
  await as(admin, "aal2");
  await action("approve", { id: c.request_id });
  await assert.rejects(action("approve", { id: c.request_id }), /CONFLICT/);
  await as(other);
  assert.equal((await desk()).applications, null);
  await as(manager);
  const visible = (await desk()).applications;
  assert.equal(visible.length, 1);
  assert.equal(visible[0].email, c.email);
  assert.equal(visible[0].response_token, undefined);
  await db.exec("reset role");
  await query("insert into auth.users values($1,null,$2,null)", [
    user,
    c.email,
  ]);
  assert.equal(
    await query("select bind_invitation($1,$2) v", [c.request_id, user]),
    true,
  );
  await query("update auth.users set email_confirmed_at=now() where id=$1", [
    user,
  ]);
  assert.equal(await query("select count(*)::int v from bookings"), 0);
  // Simulate a long wait before activating the invitation.
  await query("update applications set preferred_date=$1::date-1 where account_id=$2", [today,user]);
  for (const pw of ["first", "second"]) {
    await query("update auth.users set encrypted_password=$2 where id=$1", [
      user,
      pw,
    ]);
  }
  assert.equal(await query("select count(*)::int v from bookings"), 1);
  assert.equal(await query("select preferred_date=$1::date+1 v from bookings", [today]), true);
  assert.equal(await query("select preferred_date=$1::date-1 v from applications where account_id=$2", [today,user]), true);
  const booking = await query("select id v from bookings");
  await as(manager);
  await query("select app_command('booking.approve',$1,$2)", [{
    id: booking,
    bed_id: bed,
  }, uuid()]);
  assert.equal((await desk()).holds, null);
  assert.equal((await catalogue())[0].available, 0);
  await query("select app_command('booking.cancel',$1,$2)", [
    { id: booking },
    uuid(),
  ]);
  assert.equal((await catalogue())[0].available, 1);
  await db.exec("reset role");
  const d = application();
  assert.equal((await apply(d)).status, "pending");
  await as(admin, "aal2");
  await action("reject", { id: d.request_id, reason: "Dates unavailable" });
  // Revoke after the account link was issued. A late password change must
  // never activate an expired invitation, even if the Auth link still works.
  await db.exec("reset role");
  await query("update beds set blocked=true where id=$1", [bed]);
  const late = application(), next = application(), lateUser = uuid();
  await apply(late);
  await apply(next);
  await query("update beds set blocked=false where id=$1", [bed]);
  const offer = await token(late);
  await query("select application_response($1,true)", [offer]);
  await as(admin, "aal2");
  await action("approve", { id: late.request_id });
  await db.exec("reset role");
  await query("insert into auth.users values($1,null,$2,null)", [
    lateUser,
    late.email,
  ]);
  assert.equal(
    await query("select bind_invitation($1,$2) v", [late.request_id, lateUser]),
    true,
  );
  await query(
    "update applications set deadline=now()-interval '1 second' where id=$1",
    [late.request_id],
  );
  await query("select process_admissions() v");
  await query(
    "update auth.users set email_confirmed_at=now(), encrypted_password='late' where id=$1",
    [lateUser],
  );
  assert.equal(
    await query("select count(*)::int v from profiles where id=$1", [lateUser]),
    0,
  );
  assert.equal(
    await query("select held_bed v from applications where id=$1", [
      next.request_id,
    ]),
    bed,
  );
  assert.equal(await query("select count(*)::int v from bookings"), 1);
  await query("update profiles set status='deleted' where id=$1", [user]);
  assert.equal(
    await query(
      "select count(*)::int v from applications where account_id=$1",
      [user],
    ),
    0,
  );
  // Erasure also releases an activated but unreserved hold.
  await query("select application_response($1,true)", [await token(next)]);
  await as(admin, "aal2");
  await action("approve", { id: next.request_id });
  await db.exec("reset role");
  const newUser = uuid();
  await query("insert into auth.users values($1,now(),$2,null)", [
    newUser,
    next.email,
  ]);
  await query("select bind_invitation($1,$2)", [next.request_id, newUser]);
  await query(
    "update auth.users set encrypted_password='changed' where id=$1",
    [newUser],
  );
  assert.equal((await catalogue())[0].available, 0);
  await query("update profiles set status='deleted' where id=$1", [newUser]);
  assert.equal((await catalogue())[0].available, 1);
  assert.equal(
    await query("select status v from bookings where resident_id=$1", [
      newUser,
    ]),
    "cancelled",
  );
  const repeat = application();
  await apply(repeat);
  for (let i = 0; i < 4; i++) await apply(repeat);
  assert.match((await apply(repeat)).error, /wait/);
  console.log(
    "PASS expiry before activation, erasure of applicant contact and holds, rate limiting",
  );
  console.log(
    "PASS public catalogue, review permissions, queue order, expiry, holds, verification, activation, cancellation and rejection",
  );
} catch (e) {
  console.error(e.message, e.where, e.stack);
  process.exitCode = 1;
} finally {
  await db.close();
}
