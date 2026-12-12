import {chromium} from 'playwright';
import assert from 'node:assert/strict';
import {mkdir} from 'node:fs/promises';
const browser=await chromium.launch({headless:true,executablePath:process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE||undefined});
const origin=process.env.FALIMEES_PREVIEW_URL??'http://127.0.0.1:8080';
await mkdir('artifacts/screenshots',{recursive:true});
async function open(width){
 const page=await browser.newPage({viewport:{width,height:844}});
 await page.goto(`${origin}/?demo=resident`);
 await page.locator('flt-semantics-placeholder').waitFor({state:'attached'});
 await page.locator('flt-semantics-placeholder').evaluateAll(es=>es.forEach(e=>e.click()));
 await page.getByText('Hey, Ava!',{exact:true}).waitFor();
 await page.getByRole('tab',{name:'Me',exact:true}).click();
 await page.getByRole('button',{name:'Edit profile',exact:true}).waitFor();
 return page;
}
async function replace(page,name,value){
 const field=page.getByRole('textbox',{name,exact:true});
 await field.click();await page.waitForTimeout(150);
 await field.press('ControlOrMeta+A');await field.pressSequentially(value,{delay:10});await field.press('Tab');
}
try {
 for(const width of [390,320,880]){
  const page=await open(width);
  await page.mouse.move(2,2);await page.waitForTimeout(1300);
  await page.screenshot({path:`artifacts/screenshots/profile-personal-${width}.png`});
  assert.equal(await page.getByRole('button',{name:/Fingerprint registration/}).count(),0);
  assert.equal(await page.getByRole('button',{name:'Sign out',exact:true}).count(),1);
  assert.equal(await page.getByRole('button',{name:'Request account deletion',exact:true}).count(),1);
  await page.getByRole('button',{name:'Edit profile',exact:true}).click();
  await page.getByRole('button',{name:'Change picture',exact:true}).waitFor();
  await page.screenshot({path:`artifacts/screenshots/profile-editor-${width}.png`});
  if(width===390){
   await replace(page,'Phone','1234');
   await page.getByRole('button',{name:'Save',exact:true}).click();
   await page.getByText('Include + and country code (8–15 digits).',{exact:true}).last().waitFor();
   await replace(page,'Phone','+44 7700 900123');
   await page.getByRole('button',{name:'Change picture',exact:true}).click();
   await page.waitForTimeout(1000);
   await page.screenshot({path:'artifacts/screenshots/profile-avatar-picker.png'});
   await page.getByRole('button',{name:'Headwrap avatar',exact:true}).click();
   await page.getByRole('button',{name:'Save',exact:true}).click();
   await page.getByRole('button',{name:'Edit profile',exact:true}).waitFor();
   await page.getByRole('button',{name:'Edit profile',exact:true}).click();
   await page.getByRole('textbox',{name:'Phone',exact:true}).click();
   await page.waitForTimeout(200);
   assert.match(await page.getByRole('textbox',{name:'Phone',exact:true}).inputValue(),/\+447700900123/);
   await page.getByRole('button',{name:'Change picture',exact:true}).click();
   const chooserPromise=page.waitForEvent('filechooser');
   await page.getByRole('button',{name:'Upload photo',exact:true}).click();
   const chooser=await chooserPromise;
   await chooser.setFiles('assets/illustrations/avatars/man.png');
   await page.waitForTimeout(1200);
   await page.getByRole('button',{name:'Save',exact:true}).click();
   await page.getByRole('button',{name:'Edit profile',exact:true}).waitFor();
   await page.getByRole('button',{name:'Edit profile',exact:true}).click();
   await page.getByRole('button',{name:'Change picture',exact:true}).click();
   await page.getByRole('button',{name:'Use initials',exact:true}).click();
   await page.getByRole('button',{name:'Cancel',exact:true}).click();
   console.log('PASS phone errors, normalized save, avatar choice, photo upload and cancellation');
  } else {
   await page.getByRole('button',{name:'Cancel',exact:true}).click();
  }
  await page.getByRole('tab',{name:'Payments',exact:true}).click();
  await page.getByRole('button',{name:'Send payment details',exact:true}).waitFor();
  await page.mouse.move(2,2);await page.waitForTimeout(500);
  await page.screenshot({path:`artifacts/screenshots/payments-simple-${width}.png`});
  await page.getByRole('button',{name:'How payments work',exact:true}).click();
  await page.getByText(/Your balance updates after administrator verification/).waitFor();
  await page.getByRole('button',{name:'Got it',exact:true}).click();
  console.log('PASS profile and payment layout',width);
  await page.close();
 }
} finally {await browser.close();}
