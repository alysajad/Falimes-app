import {copyFile, readFile, mkdir, writeFile} from 'node:fs/promises';
import path from 'node:path';
import {storeLinkErrors, legalErrors, renderText, escapeHtml as h} from './release/config.mjs';
const [configPath, output = 'build/public'] = process.argv.slice(2);
if (!configPath) { console.error('Usage: node scripts/build_public_pages.mjs config/release.local.json [output-directory]'); process.exit(2); }
let config;
try { config = JSON.parse(await readFile(configPath, 'utf8')); }
catch { console.error('Public pages blocked: configuration is missing or invalid JSON.'); process.exit(1); }
const errors = [...legalErrors(config),...storeLinkErrors(config)];
if (errors.length) { console.error(`Public pages blocked:\n${errors.map(e => `- ${e}`).join('\n')}`); process.exit(1); }
const pages = JSON.parse(await readFile('assets/legal/public_pages.json', 'utf8'));
const routes = {privacy: 'privacy', support: 'support', deletion: 'delete-account'};
const links = {privacy: config.PRIVACY_POLICY_URL, support: config.SUPPORT_URL, deletion: config.ACCOUNT_DELETION_URL};
for (const [key, page] of Object.entries(pages)) {
  const subject = key === 'deletion' ? 'Falimees account deletion request' : 'Falimees support';
  const mailto = `mailto:${config.SUPPORT_EMAIL}?subject=${encodeURIComponent(subject)}`;
  const sections = page.sections.map(section => `<section><h2>${h(section.heading)}</h2><p>${h(renderText(section.body, config))}</p></section>`).join('\n');
  const html = `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="referrer" content="no-referrer"><title>${h(page.title)}</title><link rel="canonical" href="${h(links[key])}"><style>body{font:1rem/1.65 system-ui,sans-serif;color:#193c27;background:#fff;margin:0}main{max-width:48rem;margin:auto;padding:2rem 1.25rem}h1{font-size:2rem;line-height:1.2}h2{font-size:1.2rem;margin-top:1.8rem}p{white-space:pre-line;overflow-wrap:anywhere}a{color:#23653c;overflow-wrap:anywhere}a:focus-visible{outline:3px solid #4b8f48;outline-offset:4px}nav{display:flex;gap:1rem;flex-wrap:wrap;border-top:1px solid #dce7dc;padding-top:1rem}.contact{padding:1rem;background:#eef6ef;border-radius:1rem}</style></head><body><main><h1>${h(page.title)}</h1>${sections}<p class="contact"><a href="${h(mailto)}">${key === 'deletion' ? 'Email deletion request' : 'Email support'}</a><br>Or copy this address into your email service: <strong>${h(config.SUPPORT_EMAIL)}</strong></p><nav aria-label="Legal and support">${Object.entries(links).map(([name, url]) => `<a href="${h(url)}">${h(pages[name].title)}</a>`).join('')}</nav></main></body></html>`;
  const dir = path.join(output, routes[key]); await mkdir(dir, {recursive: true}); await writeFile(path.join(dir, 'index.html'), html);
}
const store = (name, url) => url
  ? `<a class="store" href="${h(url)}">Download on<b>${name}</b></a>`
  : `<span class="store">Coming soon<b>${name}</b></span>`;
const landing = (await readFile('website/index.html','utf8'))
  .replace('{{PHOTO}}', () => config.HOSTEL_PHOTO_URL
    ? `class="photo" src="${h(config.HOSTEL_PHOTO_URL)}" alt="Falimees hostel in Kochi"`
    : 'src="hostel.png" alt="Illustration of a Falimees hostel"')
  .replace('{{PLAY}}', () => store('Google Play',config.GOOGLE_PLAY_URL))
  .replace('{{APPLE}}', () => store('App Store',config.APP_STORE_URL))
  .replace(/\{\{([A-Z_]+)\}\}/g, (_,key)=>h(config[key]));
for (const [src,dest] of [
  ['illustrations/green-hostel.png','hostel.png'],['branding/app-icon.svg','app-icon.svg'],
  ...['Nunito.ttf','DMSans.ttf','nunito-OFL.txt','dmsans-OFL.txt'].map(f=>['fonts/'+f,f])
]) await copyFile('assets/'+src, path.join(output,dest));
await writeFile(path.join(output,'index.html'),landing);
console.log(`Built the landing page and three support pages in ${output}.`);
