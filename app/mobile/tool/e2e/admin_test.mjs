// A super admin's walk through the control center (/admin) in an optimized web build: the actions that
// change what gyms and the website really have, each checked with the API afterwards.
//
// Needs, all local (never production):
//   1. API on a scratch DB, seeded:  python -m scripts.e2e_seed --out <accounts.json>
//   2. flutter build web --release --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
//   3. python tool/serve_web.py 5180
// Run from the repo root:  ACCOUNTS=<accounts.json> node app/mobile/tool/e2e/admin_test.mjs
// Optional: APP_URL, API_URL, HEADED=1, CHANNEL=msedge, SHOTS=<folder for screenshots>
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';

const appUrl = process.env.APP_URL ?? 'http://localhost:5180';
const apiUrl = process.env.API_URL ?? 'http://127.0.0.1:8000/api/v1';
for (const url of [appUrl, apiUrl]) assert(['localhost', '127.0.0.1'].includes(new URL(url).hostname), 'Local only');
if (!process.env.ACCOUNTS) throw new Error('Set ACCOUNTS');
const { accounts } = JSON.parse(readFileSync(process.env.ACCOUNTS, 'utf8'));
const photo = fileURLToPath(new URL('../../../web/public/images/gym/studio-class.webp', import.meta.url));
const run = Date.now().toString(36);

const browser = await chromium.launch({ headless: !process.env.HEADED, channel: process.env.CHANNEL });
const page = await browser.newPage({ viewport: { width: 1440, height: 1000 } });
const errors = [];
page.on('pageerror', (e) => errors.push(e.message));
page.on('response', (r) => { if (r.status() >= 500) errors.push(`${r.status()} ${r.url()}`); });
page.setDefaultTimeout(10_000);

const step = (msg) => console.log(`- ${msg}`);
const shot = (name) => page.screenshot({ path: join(process.env.SHOTS ?? tmpdir(), `admin-${name}.png`) });
const btn = (name, exact = true) => page.getByRole('button', { name, exact });
const box = (name) => page.getByRole('textbox', { name });
/** Waits for words anywhere on the page, read the way a screen reader gets them. */
async function see(text) {
  const all = () => page.locator('body').ariaSnapshot();
  for (let i = 0; i < 40; i++) {
    const now = await all();
    if (text instanceof RegExp ? text.test(now) : now.includes(text)) return;
    await page.waitForTimeout(250);
  }
  throw new Error(`Never saw ${text} in:\n${(await all()).slice(-3000)}`);
}

async function api(who, method, path, body) {
  const login = await fetch(`${apiUrl}/auth/login`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ email: accounts[who].email, password: accounts[who].password }) });
  const token = (await login.json()).access_token;
  const res = await fetch(apiUrl + path, { method, headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' }, body: body && JSON.stringify(body) });
  return { status: res.status, json: await res.json().catch(() => null) };
}

/** Types like a person (focus, then keys), so Flutter's onChanged fires. */
async function type(field, text) {
  await field.click();
  await page.keyboard.press('Control+a');
  await page.keyboard.type(text, { delay: 8 });
}

async function open(path) {
  await page.goto(appUrl + path);
  const placeholder = page.locator('flt-semantics-placeholder');
  await placeholder.waitFor({ state: 'attached', timeout: 60_000 });
  await placeholder.evaluate((el) => el.click());
}

try {
  step('sign in, and land on the page that was asked for');
  await open('/admin/costs'); // as an emailed link does, before signing in
  await btn(/Email \/ password/).click();
  const boxes = page.getByRole('textbox');
  await boxes.nth(1).waitFor();
  await type(boxes.nth(0), accounts.superadmin.email);
  await type(boxes.nth(1), accounts.superadmin.password);
  await btn('Sign in').click();
  await see('From visitor to customer');
  await page.waitForTimeout(2000);
  assert.equal(new URL(page.url()).pathname, '/admin/costs');
  await open('/admin/dashboard');
  await see('Needs you');
  await shot('home');

  const gym = (await api('other_owner', 'GET', '/auth/me')).json.workspace_id;
  // A run that stopped half-way may have left these off.
  await api('superadmin', 'PUT', `/superadmin/gym-ops/${gym}/tools/crm`, { enabled: true, reason: 'Start of the test' });
  await api('superadmin', 'POST', `/superadmin/gym-ops/${gym}/website`, { action: 'restore', reason: 'Start of the test' });

  step('turn a tool off for one gym, with a reason, and on again');
  await open(`/admin/gyms/${gym}`);
  await btn(/^Tools/).click();
  const crm = page.getByRole('switch', { name: /CRM/ }).first();
  for (const [press, status] of [['Turn off', 403], ['Turn on', 200]]) {
    await crm.click();
    await type(box(/Reason/), 'Asked for it');
    await btn(press).click();
    await see(press === 'Turn off' ? /Asked for it/ : /CRM/);
    await page.waitForTimeout(800);
    assert.equal((await api('other_owner', 'GET', '/crm/leads')).status, status, press);
    await shot(`tool-${status}`);
  }

  step('block a website and restore it');
  await btn('Website').click();
  for (const press of ['Block website', 'Restore website']) {
    await btn(press).first().click();
    await type(box(/Reason/), 'Copied photos');
    await btn(press).last().click();
    await btn(press === 'Block website' ? 'Restore website' : 'Block website').first().waitFor();
  }

  step('create a coupon');
  await open('/admin/payments');
  await btn(/^Coupons/).click();
  await btn('New coupon').click();
  await type(box(/Code/), `E2E${run}`);
  await type(box(/How much/), '50');
  await shot('coupon');
  await btn('Create coupon').click();
  await see(`E2E${run}`.toUpperCase());

  step('find a gym and change its plan');
  await open('/admin/subscriptions');
  const name = (await api('superadmin', 'GET', `/superadmin/gym-ops/${gym}`)).json.name;
  await type(box(/Gym, owner or email/), name);
  for (let i = 0; i < 40 && (await btn('Change plan').count()) !== 1; i++) await page.waitForTimeout(250);
  assert.equal(await btn('Change plan').count(), 1, 'only the gym that was searched for');
  await btn('Change plan').first().click();
  await type(box(/Reason/), 'Paid by bank transfer');
  await shot('change-plan');
  await btn('Change plan').last().click();
  await see(/ is on .* until /);
  assert.equal((await api('other_owner', 'GET', '/saas-billing/subscription')).json.status, 'active');

  step('write a post with a photo, publish it, take it down');
  await open('/admin/blog/new');
  const title = `Quiet hours ${run}`;
  await type(box(/Title/).first(), title);
  await type(box(/Write here/).first(), 'Start with the hours nobody books. Offer a morning plan to people who work late, and a noon class for parents.');
  await type(box(/Summary/), 'Ideas for the slow part of the day.');
  const [chooser] = await Promise.all([page.waitForEvent('filechooser'), btn('Upload').click()]);
  await chooser.setFiles(photo);
  await btn(/Remove/).waitFor();
  await btn('Publish').click();
  await see('Live');
  await shot('post');
  const posts = async () => (await (await fetch(`${apiUrl}/blog/posts`)).text());
  const isPublic = async () => (await posts()).includes(title);
  assert(await isPublic(), 'the post is on the public blog');
  await btn('Take down').first().click();
  await btn('Take down').last().click();
  await see('Draft');
  assert(!(await isPublic()), 'the post left the public blog');

  step('download the list of users');
  await open('/admin/users');
  const [file] = await Promise.all([page.waitForEvent('download'), btn('CSV').click()]);
  assert.match(readFileSync(await file.path(), 'utf8'), /@/);

  step('jump to a page with the keyboard');
  await page.keyboard.press('Control+k');
  await page.getByRole('textbox').last().waitFor();
  await page.keyboard.type('system health', { delay: 20 });
  await page.keyboard.press('Enter');
  await page.waitForURL(/\/admin\/health/);
  await btn('Check now').click();
  await see(/CASHFREE_APP_ID or CASHFREE_SECRET_KEY is empty/);
  await shot('health');

  assert.deepEqual(errors, []);
  console.log('All steps passed');
} catch (e) {
  await shot('failed');
  console.error('Page errors:', errors);
  throw e;
} finally {
  await browser.close();
}
