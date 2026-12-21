// Hosted smoke test with the same public credentials used by Flutter.
// No accounts, messages, uploads or business records are created.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const { SUPABASE_URL, SUPABASE_ANON_KEY: key } = JSON.parse(
  await readFile(new URL('../config/local.json', import.meta.url), 'utf8')
);
const url = new URL(SUPABASE_URL);
assert.equal(url.protocol, 'https:');
assert.ok(key?.startsWith('sb_publishable_') ||
  (key?.split('.').length === 3 &&
   JSON.parse(Buffer.from(key.split('.')[1], 'base64url')).role === 'anon'),
'Use a public Supabase key');

async function request(path, payload, expected = 200) {
  const response = await fetch(new URL(path, url), {
    method: payload ? 'POST' : 'GET',
    headers: { apikey: key, 'content-type': 'application/json' },
    body: payload ? JSON.stringify(payload) : undefined,
    signal: AbortSignal.timeout(30000),
    redirect: 'error',
  });
  assert.equal(response.status, expected, path + ' returned HTTP ' + response.status);
  return response;
}

const auth = await (await request('/auth/v1/settings')).json();
assert.equal(auth.disable_signup, true);
assert.equal(auth.external?.email, true);
console.log('PASS invitation-only email access');
const items = await (await request('/rest/v1/rpc/hostel_catalogue', {})).json();
assert.ok(Array.isArray(items));
const fields = new Set(['property_id', 'name', 'locality', 'description', 'rent', 'deposit',
  'rooms', 'amenities', 'photos', 'rules', 'map_url', 'accepting', 'available']);
for (const item of items) {
  assert.ok(Object.keys(item).every(field => fields.has(field)));
  assert.ok(typeof item.name === 'string' && Number.isInteger(item.available) && item.available >= 0);
}
console.log('PASS public catalogue, published listings:', items.length);

// An invalid date is rejected before property lookup or rate-limit writes.
const invalid = await (await request('/functions/v1/api', {
  action: 'apply', preferred_date: '2000-01-01',
})).json();
assert.match(invalid.error, /tomorrow/i);
console.log('PASS application date validation through Edge and Postgres');
await request('/functions/v1/jobs', {}, 401);
console.log('PASS worker requires a private credential');
