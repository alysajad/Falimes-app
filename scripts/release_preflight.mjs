import {readFile, access} from 'node:fs/promises';
import path from 'node:path';
import {releaseErrors} from './release/config.mjs';

const configPath = process.argv[2];
if (!configPath) {
  console.error('Usage: node scripts/release_preflight.mjs config/release.local.json [--config-only]');
  process.exit(2);
}
let config;
try { config = JSON.parse(await readFile(configPath, 'utf8')); }
catch { console.error('BLOCKED: release configuration could not be read as JSON.'); process.exit(1); }
const errors = releaseErrors(config);
if (!process.argv.includes('--config-only')) {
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
  console.log('PASS local release configuration' + (process.argv.includes('--config-only') ? ' (signing not checked)' : ' and signing-file presence'));
  console.log('NOT VERIFIED: key validity, signed AAB, hosted URLs/backend, reviewer access, legal accuracy, Play account/testing and device acceptance. See docs/PLAY_RELEASE.md.');
}
