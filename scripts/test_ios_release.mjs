import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp, writeFile, rm} from 'node:fs/promises';
import {spawnSync} from 'node:child_process';
import os from 'node:os';
import path from 'node:path';
import {iosBuildErrors} from './ios_build_guard.mjs';
const config = {
  APP_ENV: 'production', ENABLE_DEMO: false, ENABLE_PUSH: false, LEGAL_APPROVED: true,
  LEGAL_ENTITY: 'Test operator fixture', SUPPORT_EMAIL: 'support@falimees-fixture.in',
  PRIVACY_LAST_UPDATED: '2026-12-21', RETENTION_NOTICE: 'Test retention fixture.',
  DELETION_TIMELINE: 'Test deletion fixture.', PROCESSOR_NOTICE: 'Test processor fixture.',
  PRIVACY_POLICY_URL: 'https://falimees-fixture.in/privacy', SUPPORT_URL: 'https://falimees-fixture.in/support',
  ACCOUNT_DELETION_URL: 'https://falimees-fixture.in/delete',
  SUPABASE_URL: 'https://falimees-fixture.supabase.co', SUPABASE_ANON_KEY: 'sb_publishable_test_only',
};
const encoded = c => Object.entries(c).map(([k,v]) => Buffer.from(`${k}=${v}`).toString('base64')).join(',');
const env = {CONFIGURATION: 'Release', PRODUCT_BUNDLE_IDENTIFIER: 'com.falimees.falimees', SDK_NAME: 'iphoneos26.2', XCODE_VERSION_ACTUAL: '2620', DART_DEFINES: encoded(config)};
test('approved production config passes the local iOS build guard', () => assert.deepEqual(iosBuildErrors(env), []));
test('debug keeps all demo roles available; debug archives do not bypass checks', () => {
  assert.deepEqual(iosBuildErrors({CONFIGURATION: 'Debug'}), []);
  assert.ok(iosBuildErrors({CONFIGURATION: 'Debug', ACTION: 'install'}).length);
});
test('preview, missing configuration, legal placeholders and push block archive', () => {
  for (const values of [{APP_ENV:'preview',ENABLE_DEMO:true}, {LEGAL_APPROVED:false}, {SUPPORT_EMAIL:''}, {ENABLE_PUSH:true}]) {
    assert.ok(iosBuildErrors({...env,DART_DEFINES:encoded({...config,...values})}).length);
  }
  assert.ok(iosBuildErrors({...env,DART_DEFINES:''}).length);
});
test('old SDK, old Xcode and different app identity block distribution', () => {
  for (const values of [{SDK_NAME:'iphoneos18.5'}, {XCODE_VERSION_ACTUAL:'1640'}, {PRODUCT_BUNDLE_IDENTIFIER:'com.example.app'}, {SDK_NAME:'iphonesimulator26.2'}]) assert.ok(iosBuildErrors({...env,...values}).length);
});
test('duplicate settings fail closed and Flutter toolchain constants are accepted', () => {
  assert.ok(iosBuildErrors({...env,DART_DEFINES:env.DART_DEFINES+','+encoded({ENABLE_DEMO:true})}).length);
  assert.deepEqual(iosBuildErrors({...env,DART_DEFINES:env.DART_DEFINES+','+encoded({FLUTTER_VERSION:'3.47.7'})}), []);
});

test('iOS preflight validates config without requiring Android signing or claiming a native build', async () => {
  const dir = await mkdtemp(path.join(os.tmpdir(), 'falimees-ios-'));
  try {
    const file = path.join(dir, 'release.json');
    await writeFile(file, JSON.stringify(config));
    const result = spawnSync(process.execPath, ['scripts/release_preflight.mjs', file, '--platform=ios', '--config-only'], {encoding:'utf8'});
    assert.equal(result.status, 0, result.stderr);
    assert.match(result.stdout, /native tooling\/signing not checked/);
    assert.match(result.stdout, /APP_STORE_RELEASE/);
    if (process.platform !== 'darwin') {
      const native = spawnSync(process.execPath, ['scripts/release_preflight.mjs', file, '--platform=ios'], {encoding:'utf8'});
      assert.equal(native.status, 1);
      assert.match(native.stderr, /requires a Mac/);
      assert.doesNotMatch(native.stderr, /android\/key.properties/);
    }
  } finally { await rm(dir, {recursive:true,force:true}); }
});
