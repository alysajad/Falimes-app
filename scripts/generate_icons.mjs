import {chromium} from 'playwright';
import {readFile,writeFile} from 'node:fs/promises';
const browser=await chromium.launch({headless:true,executablePath:process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE||undefined});
const source=await readFile('assets/branding/app-icon.svg','utf8');
const targets=new Map();
for(const size of [192,512]) for(const name of ['Icon','Icon-maskable']) targets.set(`web/icons/${name}-${size}.png`,size);
targets.set('web/favicon.png',32);
for(const [folder,size] of Object.entries({mdpi:48,hdpi:72,xhdpi:96,xxhdpi:144,xxxhdpi:192}))targets.set(`android/app/src/main/res/mipmap-${folder}/ic_launcher.png`,size);
const apple=JSON.parse(await readFile('ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json','utf8'));
for(const i of apple.images) if(i.filename) targets.set(`ios/Runner/Assets.xcassets/AppIcon.appiconset/${i.filename}`,Number(i.size.split('x')[0])*Number(i.scale.replace('x','')));
for(const [path,size] of targets){const page=await browser.newPage({viewport:{width:size,height:size},deviceScaleFactor:1});await page.setContent(`<style>body{margin:0}svg{width:100vw;height:100vh;display:block}</style>${source}`);await page.screenshot({path});await page.close();}
await browser.close();console.log(`Generated ${targets.size} icons from the original Falimees vector.`);
const manifest=JSON.parse(await readFile('web/manifest.json','utf8'));Object.assign(manifest,{name:'Falimees',short_name:'Falimees',background_color:'#F4EEDD',theme_color:'#F4EEDD',description:'Your hostel, everyday living and rent in one place.'});await writeFile('web/manifest.json',JSON.stringify(manifest,null,2)+'\n');
