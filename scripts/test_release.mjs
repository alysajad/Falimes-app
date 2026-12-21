import test from 'node:test';
import assert from 'node:assert/strict';
import {readFile, mkdtemp, rm} from 'node:fs/promises';
import {spawnSync} from 'node:child_process';
import os from 'node:os';
import path from 'node:path';
import {releaseErrors, renderText, escapeHtml, legalErrors} from './release/config.mjs';
// Synthetic public values only. No live requests or production identities.
const config = {
  APP_ENV: 'production', ENABLE_DEMO: false, ENABLE_PUSH: false, LEGAL_APPROVED: true,
  SUPABASE_URL: 'https://fixture.supabase.co', SUPABASE_ANON_KEY: 'sb_publishable_fixture',
  LEGAL_ENTITY: 'Fixture operator', SUPPORT_EMAIL: 'support@falimees-fixture.in',
  PRIVACY_POLICY_URL: 'https://falimees-fixture.in/privacy/', SUPPORT_URL: 'https://falimees-fixture.in/support/',
  ACCOUNT_DELETION_URL: 'https://falimees-fixture.in/delete-account/', PRIVACY_LAST_UPDATED: '2026-12-21',
  RETENTION_NOTICE: 'Fixture retention schedule; never publish this test content.',
  DELETION_TIMELINE: 'Fixture deletion processing timetable.', PROCESSOR_NOTICE: 'Fixture service provider processing notice.'
};
test('production configuration is explicit and rejects demo, placeholders and private credentials', () => {
  assert.deepEqual(releaseErrors(config), []);
  for (const invalid of [null, [], 'invalid']) assert.ok(releaseErrors(invalid).length);
  for (const update of [
    {ENABLE_DEMO: true}, {ENABLE_DEMO: 'TRUE'}, {APP_ENV: 'development'}, {LEGAL_APPROVED: false},
    {SUPPORT_EMAIL: ''}, {LEGAL_ENTITY: 'YOUR_COMPANY'}, {SUPABASE_ANON_KEY: 'sb_secret_fixture'},
    {SUPABASE_SERVICE_ROLE_KEY: 'fixture'}, {PRIVACY_POLICY_URL: 'http://falimees-fixture.in/privacy'},
    {ACCOUNT_DELETION_URL: 'https://falimees-fixture.in/#/delete-account'}, {ENABLE_PUSH: true},
    {PRIVACY_LAST_UPDATED: '2026-02-30'}, {SUPPORT_EMAIL: 'support@example.com'},
  ]) assert.ok(releaseErrors({...config, ...update}).length, JSON.stringify(Object.keys(update)));
});
test('legal text substitution escapes HTML and rejects unresolved fields', () => {
  assert.equal(escapeHtml(renderText('{{LEGAL_ENTITY}}', {...config, LEGAL_ENTITY: '<script>bad</script>'})), '&lt;script&gt;bad&lt;/script&gt;');
  assert.throws(() => renderText('{{UNKNOWN}}', config));
  assert.ok(legalErrors({...config, DELETION_TIMELINE: '{{TODO}}'}).length);
});
test('public page generation requires approval and produces no-login deletion instructions', async () => {
  const dir = await mkdtemp(path.join(os.tmpdir(), 'falimees-legal-'));
  try {
    const {writeFile} = await import('node:fs/promises');
    const input = path.join(dir, 'config.json');
    await writeFile(input, JSON.stringify({...config, LEGAL_ENTITY: '<script>operator</script>'}));
    const result = spawnSync(process.execPath, ['scripts/build_public_pages.mjs', input, path.join(dir, 'public')], {encoding:'utf8'});
    assert.equal(result.status, 0, result.stderr);
    const home = await readFile(path.join(dir, 'public/index.html'), 'utf8');
    assert.match(home, /Coming soon/);
    assert.doesNotMatch(home, /{{|<script/);
    assert.ok(releaseErrors({...config, GOOGLE_PLAY_URL:'https://bad.example/'}).length);
    await writeFile(input, JSON.stringify({...config, HOSTEL_PHOTO_URL:'https://falimees-fixture.in/hostel.jpg', GOOGLE_PLAY_URL:'https://play.google.com/store/apps/details?id=com.falimees.falimees', APP_STORE_URL:'https://apps.apple.com/in/app/falimees/id12345'}));
    const live = spawnSync(process.execPath, ['scripts/build_public_pages.mjs', input, path.join(dir, 'live')]);
    assert.equal(live.status,0);
    const page = await readFile(path.join(dir,'live/index.html'),'utf8');
    assert.match(page,/class="photo" src="https:\/\/falimees-fixture.in\/hostel.jpg"/);
    assert.match(page,/href="https:\/\/play.google.com/);
    assert.match(page,/href="https:\/\/apps.apple.com/);
    const html = await readFile(path.join(dir, 'public/delete-account/index.html'), 'utf8');
    assert.match(html, /mailto:support@falimees-fixture.in\?subject=Falimees%20account%20deletion%20request/);
    assert.match(html, /cannot sign in/);
    assert.match(html, /&lt;script&gt;operator&lt;\/script&gt;/);
    assert.doesNotMatch(html, /<script|\{\{/);
    await writeFile(input, JSON.stringify({...config, LEGAL_APPROVED: false}));
    const rejected = spawnSync(process.execPath, ['scripts/build_public_pages.mjs', input, path.join(dir, 'unapproved')], {encoding:'utf8'});
    assert.equal(rejected.status, 1);
  } finally { await rm(dir, {recursive:true, force:true}); }
});
