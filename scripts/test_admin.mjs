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
    await page.goto(`${origin}/?demo=admin`);
    await page.locator('flt-semantics-placeholder').waitFor({state: 'attached'});
    await page.locator('flt-semantics-placeholder').evaluateAll(es => es.forEach(e => e.click()));
    await page.getByText('Approval desk', {exact: true}).waitFor();
    const button = name => page.getByRole('button', {name, exact: typeof name === 'string'});
    const capture = async name => {
      await page.mouse.move(1, 1);
      await page.waitForTimeout(1000);
      await page.screenshot({path: `artifacts/screenshots/admin-${name}-${width}.png`});
    };
    const navigate = async (name, mobile = name) => {
      if (width < 1024) await page.getByRole('tab', {name: mobile, exact: true}).click();
      else await button(name).click();
    };
    const morePage = async name => {
      if (width < 1024) {
        await navigate('More');
        await button(new RegExp('^' + name)).click();
      } else await navigate(name);
    };
    await capture('overview');
    await navigate('Finance');
    await page.getByText('Payment desk', {exact: true}).waitFor();
    await capture('finance');
    await button(/^Isha Menon/).click();
    await button('Verify payment').waitFor();
    await capture('payment-review');
    await button('Verify payment').click();
    await page.getByRole('textbox', {name: 'Bank verification reference / note', exact: true}).waitFor();
    assert.match(await page.locator('body').ariaSnapshot(), /I verified this transaction in the bank records/);
    await button('Cancel').click();
    await button('Close').click();
    await page.getByRole('checkbox', {name: 'Salaries', exact: true}).click();
    await button('Add').click();
    await page.getByRole('textbox', {name: 'Payee', exact: true}).waitFor();
    await button('Cancel').click();
    await navigate('Residents', 'People');
    await button(/^Nora James/).waitFor();
    await capture('people');
    await button(/^Nora James/).click();
    await button('Verify identity').click();
    await page.getByRole('alertdialog').waitFor();
    await button('Cancel').click();
    await button('Close').click();
    await morePage('Operations');
    await capture('operations');
    await button('Account requests').scrollIntoViewIfNeeded();
    await button('Account requests').click();
    await page.getByRole('textbox', {name: 'Search this list', exact: true}).waitFor();
    await button('Back to tasks').click();
    await button('Reviewed feedback').scrollIntoViewIfNeeded();
    await button('Reviewed feedback').click();
    await page.getByRole('textbox', {name: 'Search this list', exact: true}).waitFor();
    await morePage('Settings');
    await button('Manage property assignments').waitFor();
    await capture('settings');
    await button('Manage property assignments').click();
    await page.getByRole('alertdialog').waitFor();
    await button('Cancel').click();
    await button(/^Storage & retention/).scrollIntoViewIfNeeded();
    await button(/^Storage & retention/).click();
    await button('Configure retention policy').waitFor();
    await button('Record a retention hold').waitFor();
    await morePage('Reports');
    await button('Financial breakdown').first().waitFor();
    await capture('reports');
    await button('Financial breakdown').first().click();
    await page.getByText(/Salaries Paid/).waitFor();
    await button('Manager activity').scrollIntoViewIfNeeded();
    await button('Manager activity').click();
    await page.getByText(/operational entries|No manager activity/).waitFor();
    console.log(`PASS admin payment/identity review forms, salaries, operations, staff controls and reports at ${width}px`);
    await page.close();
  }
  assert.deepEqual(errors, []);
} catch (e) {
  console.error(e);
  for (const context of browser.contexts()) for (const page of context.pages()) {
    console.error((await page.locator('body').ariaSnapshot()).slice(-6500));
    await page.screenshot({path: 'artifacts/screenshots/admin-failure.png'});
  }
  process.exitCode = 1;
} finally { await browser.close(); }
