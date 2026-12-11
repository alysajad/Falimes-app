import { chromium } from 'playwright';
import {spawn} from 'node:child_process';
import { mkdir } from 'node:fs/promises';
import assert from 'node:assert/strict';
const origin=process.env.FALIMEES_PREVIEW_URL??'http://127.0.0.1:8091';
let server;
if(!process.env.FALIMEES_PREVIEW_URL) {
 server=spawn('python3',['-m','http.server','8091','--bind','127.0.0.1','--directory','build/web'],{stdio:'ignore'});
 for(let i=0;i<50;i++){try{if((await fetch(origin)).ok)break;}catch(_){} await new Promise(r=>setTimeout(r,100));}
}

const browser=await chromium.launch({headless:true,executablePath:process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE||undefined});
await mkdir('artifacts/screenshots',{recursive:true});
const errors=[];
async function open(role,width,height){
 const page=await browser.newPage({viewport:{width,height}});
 page.on('pageerror',e=>errors.push(e.message));
 await page.goto(`${origin}/?demo=${role}`);
 await page.locator('flt-semantics-placeholder').waitFor({state:'attached'});
 await page.locator('flt-semantics-placeholder').evaluateAll(es=>es.forEach(e=>e.click()));
 await page.getByText('Demo workspace · sample data only',{exact:true}).waitFor();
 return page;
}
async function enter(page,label,value) {
 const field=page.getByRole('textbox',{name:label,exact:true});
 await field.click();
 await page.waitForTimeout(200);
 // Flutter attaches its text-input bridge after focus; real keystrokes preserve edits across fields.
 await field.pressSequentially(value,{delay:25});
 await field.press('Tab');
}
try{
 const resident=await open('resident',390,844);
 await resident.getByText('Hey, Ava!',{exact:true}).waitFor();
 await resident.waitForTimeout(600);
 await resident.screenshot({path:'artifacts/screenshots/resident-home.png'});
 await resident.getByRole('button',{name:'Rent',exact:true}).click();
 await resident.getByRole('button',{name:'View payments',exact:true}).waitFor();
 await resident.screenshot({path:'artifacts/screenshots/resident-rent-overview.png'});
 await resident.getByRole('button',{name:'Next overview',exact:true}).click();
 await resident.getByRole('button',{name:'View services',exact:true}).waitFor();
 await resident.getByRole('button',{name:'My stay',exact:true}).click();
 await resident.getByRole('button',{name:'View my stay',exact:true}).waitFor();
 console.log('PASS resident showcase tabs and arrow navigation');
 await resident.getByRole('tab',{name:'Payments',exact:true}).click();
 await resident.getByRole('button',{name:'Send payment details',exact:true}).click();
 await resident.getByRole('textbox',{name:'Amount paid',exact:true}).click();
 await resident.waitForTimeout(200);
 await resident.getByRole('textbox',{name:'Amount paid',exact:true}).press('ControlOrMeta+A');
 await resident.getByRole('textbox',{name:'Amount paid',exact:true}).pressSequentially('1250',{delay:25});
 await enter(resident,'UPI transaction reference','DEMO123456789');
 await enter(resident,'Payer name / relationship','Parent browser test');
 await resident.getByRole('button',{name:'Send payment details',exact:true}).click();
 await resident.getByRole('alertdialog').waitFor({state:'detached'});
 await resident.getByRole('button',{name:/DEMO123456789/}).waitFor();
 assert.match(await resident.locator('body').ariaSnapshot(),/DEMO123456789/);
 await resident.screenshot({path:'artifacts/screenshots/resident-payments.png'});
 await resident.getByRole('tab',{name:'Services',exact:true}).click();
 await resident.getByText('Everyday living',{exact:true}).waitFor();
 await resident.screenshot({path:'artifacts/screenshots/resident-services.png'});
 await resident.getByRole('button',{name:/Complaints & support Tell/}).click();
 await resident.getByRole('button',{name:'New ticket',exact:true}).click();
 await enter(resident,'Title','Browser test leaking tap');
 await enter(resident,'Details','The washroom tap needs attention.');
 await resident.getByRole('button',{name:'Save request',exact:true}).click();
 await resident.getByRole('alertdialog').waitFor({state:'detached'});
 await resident.getByRole('button',{name:/Browser test leaking tap/}).waitFor();
 assert.match(await resident.locator('body').ariaSnapshot(),/Browser test leaking tap/);
 console.log('PASS mobile navigation, payment submission and complaint creation');
 await resident.getByRole('tab',{name:'Services',exact:true}).click();
 await resident.getByRole('button',{name:/Laundry A fresh/}).click();
 await resident.getByText('Book your wash.',{exact:true}).waitFor();
 await resident.getByRole('button',{name:'Tomorrow',exact:true}).click();
 await resident.getByRole('button',{name:'10:00 AM, Booked',exact:true}).click();
 await resident.getByRole('button',{name:'Choose another hour',exact:true}).waitFor();
 assert.match(await resident.locator('body').ariaSnapshot(),/BOOKED/);
 assert.equal(await resident.getByRole('button',{name:'Choose another hour',exact:true}).isDisabled(),true);
 assert.doesNotMatch(await resident.locator('body').ariaSnapshot(),/Isha/);
 await resident.getByRole('button',{name:'9:00 AM, Available',exact:true}).click();
 await resident.getByRole('button',{name:'Book this hour',exact:true}).waitFor();
 await resident.screenshot({path:'artifacts/screenshots/resident-laundry-clock.png'});
 await resident.getByRole('button',{name:'Book this hour',exact:true}).click();
 await resident.getByRole('button',{name:'Confirm booking',exact:true}).click();
 await resident.getByRole('alertdialog').waitFor({state:'detached'});
 await resident.getByRole('button',{name:'Already booked tomorrow',exact:true}).waitFor();
 await resident.mouse.wheel(0,500);
 await resident.getByRole('button',{name:'Cancel',exact:true}).click();
 await resident.getByRole('button',{name:'Cancel booking',exact:true}).click();
 await resident.getByRole('alertdialog').waitFor({state:'detached'});
 await resident.getByRole('button',{name:'9:00 AM, Available',exact:true}).waitFor();
 await resident.setViewportSize({width:1000,height:850});
 await resident.mouse.wheel(0,-1500);
 await resident.waitForTimeout(300);
 await resident.screenshot({path:'artifacts/screenshots/resident-laundry-desktop.png'});
 console.log('PASS two-day laundry clock, occupied-hour privacy, booking and cancellation');

 const manager=await open('manager',1440,1000);
 await manager.getByText('Approval desk',{exact:true}).waitFor();
 await manager.screenshot({path:'artifacts/screenshots/manager-dashboard.png'});
 await manager.getByRole('button',{name:'Finance',exact:true}).click();
 await manager.waitForTimeout(300);
 assert.doesNotMatch(await manager.locator('body').ariaSnapshot(),/Salaries/);
 console.log('PASS manager dashboard and finance visibility');
 const admin=await open('admin',1440,1000);
 await admin.getByText('Approval desk',{exact:true}).waitFor();
 await admin.screenshot({path:'artifacts/screenshots/admin-dashboard.png'});
 await admin.getByRole('button',{name:'Finance',exact:true}).click();
 await admin.waitForTimeout(300);
 assert.match(await admin.locator('body').ariaSnapshot(),/Salaries/);
 console.log('PASS administrator financial controls');
 assert.deepEqual(errors,[],'No uncaught browser errors');
 console.log('Screenshots saved in artifacts/screenshots. Demo behavior only; live Auth, Storage and delivery need staging checks.');
}catch(error){
 console.error(error);
 for(const context of browser.contexts())for(const page of context.pages()) {
   console.error((await page.locator('body').ariaSnapshot()).slice(-4500));
   await page.screenshot({path:'artifacts/screenshots/browser-failure.png'});
 }
 process.exitCode=1;
}finally{await browser.close();server?.kill();}
