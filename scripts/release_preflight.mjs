import {readFile, access} from 'node:fs/promises';
import path from 'node:path';
import {spawnSync} from 'node:child_process';
import {iosConfigurationErrors} from './ios_build_guard.mjs';
import {releaseErrors} from './release/config.mjs';

const configPath = process.argv[2];
if (!configPath) {
  console.error('Usage: node scripts/release_preflight.mjs config/release.local.json [--config-only] [--platform=android|ios]');
  process.exit(2);
}
let config;
try { config = JSON.parse(await readFile(configPath, 'utf8')); }
catch { console.error('BLOCKED: release configuration could not be read as JSON.'); process.exit(1); }
const platform = process.argv.find(arg => arg.startsWith('--platform='))?.split('=')[1] ?? 'android';
if (!['android', 'ios'].includes(platform)) { console.error('Unknown platform. Use android or ios.'); process.exit(2); }
const errors = platform === 'ios' ? iosConfigurationErrors(config) : releaseErrors(config);
if (platform === 'ios' && !process.argv.includes('--config-only')) {
  if (process.platform !== 'darwin') errors.push('Native iOS preflight requires a Mac with Xcode 26+. Use --config-only for portable configuration checks.');
  else {
    const xcode = spawnSync('xcodebuild', ['-version'], {encoding:'utf8'});
    const sdk = spawnSync('xcrun', ['--sdk', 'iphoneos', '--show-sdk-version'], {encoding:'utf8'});
    if (xcode.status !== 0 || Number(xcode.stdout?.match(/Xcode (\d+)/)?.[1] ?? 0) < 26) errors.push('Select Xcode 26+ with xcode-select.');
    if (sdk.status !== 0 || Number.parseInt(sdk.stdout ?? '0',10) < 26) errors.push('iOS SDK 26+ is required.');
  }
}
if (platform === 'android' && !process.argv.includes('--config-only')) {
  try {
    const props = Object.fromEntries((await readFile('android/key.properties', 'utf8')).split(/\r?\n/).filter(line => line.trim() && !line.trim().startsWith('#')).map(line => {
      const at = line.indexOf('='); return [line.slice(0, at).trim(), line.slice(at + 1).trim()];
    }));
    for (const key of ['storeFile', 'storePassword', 'keyAlias', 'keyPassword']) if (!props[key]) errors.push(`Signing: ${key} is missing`);
    if (props.storeFile) {
      try { await access(path.resolve('android/app', props.storeFile)); }
      catch { errors.push('Signing: keystore file is missing or unreadable'); }
    }
  } catch { errors.push('Signing: android/key.properties is missing or unreadable'); }
}
if (errors.length) {
  console.error(`RELEASE BLOCKED (${errors.length} checks):\n${errors.map(e => `- ${e}`).join('\n')}`);
  process.exitCode = 1;
} else {
  console.log(`PASS ${platform} local release configuration` + (process.argv.includes('--config-only') ? ' (native tooling/signing not checked)' : platform === 'ios' ? ' and Xcode/SDK versions' : ' and signing-file presence'));
  console.log(`NOT VERIFIED: signing validity, native distribution artifact, hosted URLs/backend, reviewer access, legal accuracy, store account and physical-device acceptance. See docs/${platform === 'ios' ? 'APP_STORE_RELEASE' : 'PLAY_RELEASE'}.md.`);
}
