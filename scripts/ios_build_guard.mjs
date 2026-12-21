// Runs inside Xcode before Flutter compilation. Public settings only; never log values.
import {fileURLToPath} from 'node:url';
import {releaseErrors, enabled} from './release/config.mjs';

export function iosConfigurationErrors(config) {
  const errors = releaseErrors(config);
  if (enabled(config?.ENABLE_PUSH)) errors.push('iOS push is not provisioned. Keep ENABLE_PUSH=false until APNs, entitlements and physical-device delivery are configured and tested.');
  return errors;
}
export function iosBuildErrors(env) {
  const archive = env.ACTION === 'install' || env.DEPLOYMENT_LOCATION === 'YES';
  const release = /release|profile/i.test(env.CONFIGURATION ?? '') || ['release', 'profile'].includes(env.FLUTTER_BUILD_MODE);
  if (!archive && !release) return [];
  let config = {};
  try {
    for (const encoded of (env.DART_DEFINES ?? '').split(',').filter(Boolean)) {
      const entry = Buffer.from(encoded, 'base64').toString('utf8');
      const at = entry.indexOf('=');
      if (at < 1) throw Error('invalid');
      const key = entry.slice(0, at);
      if (Object.hasOwn(config, key)) throw Error('duplicate');
      // Flutter itself injects these toolchain constants; they are not app config.
      if (['FLUTTER_VERSION', 'FLUTTER_CHANNEL', 'FLUTTER_GIT_URL', 'FLUTTER_FRAMEWORK_REVISION', 'FLUTTER_ENGINE_REVISION', 'FLUTTER_DART_VERSION'].includes(key)) continue;
      config[key] = entry.slice(at + 1);
    }
  } catch { return ['Invalid or duplicate DART_DEFINES; regenerate with the approved JSON file.']; }
  const errors = iosConfigurationErrors(config);
  if (env.PRODUCT_BUNDLE_IDENTIFIER !== 'com.falimees.falimees') errors.push('Use the registered Falimees bundle identifier.');
  if (!env.SDK_NAME?.startsWith('iphoneos')) errors.push('Distribution requires the iPhoneOS SDK. Use Debug for simulator previews.');
  const sdk = Number.parseInt(env.SDK_NAME?.replace(/^iphoneos/, '') ?? '', 10);
  if (!Number.isFinite(sdk) || sdk < 26) errors.push('Use iOS SDK 26 or later.');
  const xcode = Number(env.XCODE_VERSION_ACTUAL ?? 0);
  if (!Number.isFinite(xcode) || xcode < 2600) errors.push('Use Xcode 26 or later.');
  return errors;
}
if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  const errors = iosBuildErrors(process.env);
  if (errors.length) {
    console.error(`iOS BUILD BLOCKED:\n${errors.map(e => `- ${e}`).join('\n')}`);
    process.exitCode = 1;
  }
}
