import { chromium } from 'playwright';
import { mkdir } from 'node:fs/promises';
import assert from 'node:assert/strict';

const browser = await chromium.launch({headless: true, executablePath: process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE || undefined});
const origin = process.env.FALIMEES_PREVIEW_URL || 'http://127.0.0.1:8080';
await mkdir('artifacts/screenshots', {recursive: true});
const errors = [];
try {
  for (const width of [390, 320, 1440]) {
    const page = await browser.newPage({viewport: {width, height: width > 1000 ? 1000 : 844}});
    page.on('pageerror', e => errors.push(e.message));
    await page.goto(`${origin}/?demo=manager`);
    await page.locator('flt-semantics-placeholder').waitFor({state: 'attached'});
    await page.locator('flt-semantics-placeholder').evaluateAll(es => es.forEach(e => e.click()));
    await page.getByText('Needs attention', {exact: true}).waitFor();
    const capture = async name => {
      await page.mouse.move(1, 1);
      await page.waitForTimeout(350);
      await page.screenshot({path: `artifacts/screenshots/manager-${name}-${width}.png`});
    };
    const navigate = async (name, mobile = name) => {
      if (width < 1024) await page.getByRole('tab', {name: mobile, exact: true}).click();
      else await page.getByRole('button', {name, exact: true}).click();
    };
    const morePage = async name => {
      if (width < 1024) {
        await navigate('More');
        await page.getByRole('button', {name: new RegExp('^' + name)}).click();
      } else await navigate(name);
    };
    await capture('home');
    await navigate('Residents');
    await page.getByRole('button', {name: /^Ava Thomas/}).waitFor();
    await capture('residents');
    await page.getByRole('button', {name: /^Ava Thomas/}).click();
    await page.getByRole('button', {name: /^Record details/}).click();
    assert.doesNotMatch(await page.locator('body').ariaSnapshot(), /Verify identity|Set rent & deposit/);
    await page.getByRole('button', {name: 'Close', exact: true}).click();

    await navigate('Operations', 'Tasks');
    await page.getByText('House care', {exact: true}).waitFor();
    await capture('operations');
    await page.getByRole('button', {name: /^Cleaning & waste/}).click();
    await page.getByRole('button', {name: /^Evening waste collection/}).click();
    await page.getByRole('button', {name: 'Mark completed', exact: true}).click();
    await page.getByRole('textbox', {name: 'Staff name / worker reference', exact: true}).waitFor();
    await page.getByRole('button', {name: 'Cancel', exact: true}).click();
    await page.getByRole('button', {name: 'Close', exact: true}).click();

    await morePage('Finance');
    await page.getByText('Payment desk', {exact: true}).waitFor();
    assert.doesNotMatch(await page.locator('body').ariaSnapshot(), /Salaries/);
    await capture('finance');
    await page.getByRole('checkbox', {name: 'Expenses', exact: true}).click();
    await page.getByRole('button', {name: /^Cleaning supplies/}).click();
    await page.getByRole('button', {name: /^Record details/}).waitFor();
    await capture('record');
    await page.getByRole('button', {name: 'Close', exact: true}).click();

    await morePage('Bookings');
    await page.getByText('Arrivals & stays', {exact: true}).waitFor();
    await capture('bookings');
    await morePage('Properties');
    await page.getByText('Rooms & beds', {exact: true}).waitFor();
    await capture('properties');
    await morePage('Reports');
    await page.getByRole('button', {name: /^Financial breakdown/}).first().waitFor();
    await capture('reports');
    await page.getByRole('button', {name: /^Occupancy & operations/}).first().click();
    await page.getByText(/Tasks completed/).waitFor();
    await morePage('Settings');
    await page.getByText(/Your account/).waitFor();
    await capture('settings');
    assert.doesNotMatch(await page.locator('body').ariaSnapshot(), /Manage property assignments|Run daily reconciliation/);
    console.log(`PASS manager navigation, details, task action, finance permissions and reports at ${width}px`);
    await page.close();
  }
  assert.deepEqual(errors, []);
} catch (e) {
  console.error(e);
  for (const context of browser.contexts()) for (const page of context.pages()) {
    console.error((await page.locator('body').ariaSnapshot()).slice(-6000));
    await page.screenshot({path: 'artifacts/screenshots/manager-failure.png'});
  }
  process.exitCode = 1;
} finally {
  await browser.close();
}
