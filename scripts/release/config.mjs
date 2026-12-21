// Build-time validation; never logs config values or signing credentials.
export const legalKeys = ['LEGAL_ENTITY', 'SUPPORT_EMAIL', 'PRIVACY_LAST_UPDATED', 'RETENTION_NOTICE', 'DELETION_TIMELINE', 'PROCESSOR_NOTICE'];
export const urlKeys = ['PRIVACY_POLICY_URL', 'SUPPORT_URL', 'ACCOUNT_DELETION_URL'];
const allowed = new Set(['HOSTEL_PHOTO_URL','GOOGLE_PLAY_URL','APP_STORE_URL','APP_ENV', 'ENABLE_DEMO', 'ENABLE_PUSH', 'LEGAL_APPROVED', 'SUPABASE_URL', 'SUPABASE_ANON_KEY', ...legalKeys, ...urlKeys, 'FCM_API_KEY', 'FCM_APP_ID', 'FCM_SENDER_ID', 'FCM_PROJECT_ID', 'FCM_IOS_BUNDLE_ID']);
export const enabled = value => value === true || value === 'true';
export function validPublicUrl(value) {
  try {
    const u = new URL(value);
    return u.protocol === 'https:' && !u.username && !u.password && !u.hash && !u.search &&
      u.hostname.includes('.') && !/localhost|example\.(com|org|net)|\.invalid$|\.test$|your[_-]/i.test(u.hostname) &&
      !/^\d+(\.\d+){3}$/.test(u.hostname);
  } catch { return false; }
}
export function legalErrors(config) {
  if (!config || typeof config !== 'object' || Array.isArray(config)) return ['Configuration must be a JSON object'];
  const errors = [];
  for (const key of legalKeys) {
    const value = config[key];
    if (typeof value !== 'string' || !value.trim() || /\{\{|\bTODO\b|PLACEHOLDER|YOUR[_ ]|awaiting approval/i.test(value)) errors.push(`${key}: final operator-approved value required`);
  }
  if (!/^[^\s@<>]+@[^\s@<>]+\.[^\s@<>]+$/.test(config.SUPPORT_EMAIL ?? '') || /@.*(?:example\.(?:com|org|net)|\.invalid|\.test)$/i.test(config.SUPPORT_EMAIL ?? '')) errors.push('SUPPORT_EMAIL: a real monitored address is required');
  const date = config.PRIVACY_LAST_UPDATED ?? '';
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date) || Number.isNaN(Date.parse(date)) || new Date(date).toISOString().slice(0, 10) !== date) errors.push('PRIVACY_LAST_UPDATED: valid YYYY-MM-DD date required');
  for (const key of urlKeys) if (!validPublicUrl(config[key])) errors.push(`${key}: public HTTPS URL without login tokens, query or fragment required`);
  if (new Set(urlKeys.map(key => config[key])).size !== urlKeys.length) errors.push('Public policy, support and deletion pages must have distinct URLs');
  if (!enabled(config.LEGAL_APPROVED)) errors.push('LEGAL_APPROVED: operator approval must be recorded before publication');
  return errors;
}
export function storeLinkErrors(config) {
  const errors = [];
  if (!config || typeof config !== 'object') return errors;
  if (config.HOSTEL_PHOTO_URL && !validPublicUrl(config.HOSTEL_PHOTO_URL)) errors.push('HOSTEL_PHOTO_URL must be a public HTTPS image URL');
  for (const [key, host] of [['GOOGLE_PLAY_URL', 'play.google.com'], ['APP_STORE_URL', 'apps.apple.com']]) {
    if (!config[key]) continue;
    try {
      const url = new URL(config[key]);
      const validPath = key === 'GOOGLE_PLAY_URL'
        ? url.pathname === '/store/apps/details' && url.searchParams.get('id') === 'com.falimees.falimees'
        : /\/id[0-9]+\/?$/.test(url.pathname);
      if (url.origin !== 'https://' + host || url.username || url.password || !validPath) throw Error();
    } catch { errors.push(key+' must link to the Falimees store listing on '+host); }
  }
  return errors;
}
export function releaseErrors(config) {
  if (!config || typeof config !== 'object' || Array.isArray(config)) return ['Configuration must be a JSON object'];
  const errors = [...legalErrors(config),...storeLinkErrors(config)];
  for (const key of Object.keys(config)) if (!allowed.has(key)) errors.push(`${key}: unrecognized field; keep secrets out of client configuration`);
  for (const key of ['ENABLE_DEMO', 'ENABLE_PUSH', 'LEGAL_APPROVED']) if (![true, false, 'true', 'false'].includes(config[key])) errors.push(`${key}: explicit boolean required`);
  if (config.APP_ENV !== 'production') errors.push('APP_ENV: production required');
  if (enabled(config.ENABLE_DEMO)) errors.push('ENABLE_DEMO: must be false in the production app');
  if (!validPublicUrl(config.SUPABASE_URL)) errors.push('SUPABASE_URL: public HTTPS project URL required');
  let publicKey = typeof config.SUPABASE_ANON_KEY === 'string' && /^sb_publishable_[A-Za-z0-9_-]+$/.test(config.SUPABASE_ANON_KEY);
  if (!publicKey && typeof config.SUPABASE_ANON_KEY === 'string') {
    try {
      const pieces = config.SUPABASE_ANON_KEY.split('.');
      publicKey = pieces.length === 3 && JSON.parse(Buffer.from(pieces[1], 'base64url').toString()).role === 'anon';
    } catch { /* Unrecognized values fail closed. This is classification, not token authentication. */ }
  }
  if (!publicKey) errors.push('SUPABASE_ANON_KEY: only a public publishable/anon key is allowed');
  if (enabled(config.ENABLE_PUSH)) {
    for (const key of ['FCM_API_KEY', 'FCM_APP_ID', 'FCM_SENDER_ID', 'FCM_PROJECT_ID']) if (typeof config[key] !== 'string' || !config[key].trim()) errors.push(`${key}: required when ENABLE_PUSH is true`);
  }
  return errors;
}
export function renderText(value, config) {
  return value.replace(/\{\{([A-Z_]+)\}\}/g, (_, key) => {
    if (!legalKeys.includes(key) || !config[key]) throw new Error(`Missing legal text: ${key}`);
    return key === 'PRIVACY_LAST_UPDATED' ? config[key].split('-').reverse().join('/') : config[key];
  });
}
export function escapeHtml(value) {
  return String(value).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
}
