// Browser check for the member "Submit Payment Proof" sheet in an optimized (dart2js) web build.
// A dart2js-only bug once left the sheet open after a successful submit; this guards it.
//
// Needs, all local (never production):
//   1. API on a scratch DB, seeded:  python -m scripts.e2e_seed --out <accounts.json>
//   2. flutter build web --release --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
//   3. python tool/serve_web.py 5180
// Run from the repo root (root node_modules has playwright):
//   ACCOUNTS=<accounts.json> node app/mobile/tool/e2e/proof_sheet_test.mjs
// Optional: APP_URL (default http://localhost:5180), HEADED=1, CHROMIUM=<browser executable>
// when the installed Playwright browser build differs from this playwright package.
import { readFileSync, writeFileSync, mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { chromium } from 'playwright';

const appUrl = process.env.APP_URL ?? 'http://localhost:5180';
if (!process.env.ACCOUNTS) throw new Error('Set ACCOUNTS to the e2e_seed output file');
const { member } = JSON.parse(readFileSync(process.env.ACCOUNTS, 'utf8')).accounts;

// A real 1x1 PNG: the picker and the upload both check the file type.
const png = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
  'base64',
);
const proofFile = join(mkdtempSync(join(tmpdir(), 'repsi-proof-')), 'payment.png');
writeFileSync(proofFile, png);

const browser = await chromium.launch({ headless: !process.env.HEADED, executablePath: process.env.CHROMIUM || undefined });
const page = await browser.newPage({ viewport: { width: 420, height: 860 } });
const step = (msg) => console.log(`- ${msg}`);

try {
  await page.goto(`${appUrl}/auth/login`);
  // Flutter draws to a canvas; this turns on the accessibility tree Playwright reads.
  // It sits off-screen, so click it from script.
  const placeholder = page.locator('flt-semantics-placeholder');
  await placeholder.waitFor({ state: 'attached', timeout: 30_000 });
  await placeholder.evaluate((el) => el.click());

  step('sign in as the seeded member');
  await page.getByRole('button', { name: 'Sign in with email and password' }).click();
  // RepsiTextField draws its label above the field, so the boxes are found by order.
  const boxes = page.getByRole('textbox');
  await boxes.nth(1).waitFor();
  await boxes.nth(0).fill(member.email);
  await boxes.nth(1).fill(member.password);
  await page.getByRole('button', { name: 'Sign in', exact: true }).click();

  step('open the fee due from the membership card');
  const fees = page.getByRole('button', { name: /fee due.*Pay now/ }).first();
  const goal = page.getByText(/What's your main goal/);
  await fees.or(goal).first().waitFor({ timeout: 30_000 });
  if (await goal.isVisible()) {
    // A member who never answered is asked their goal once; skip it.
    await page.getByRole('button', { name: 'Close', exact: true }).click();
  }
  await fees.click({ timeout: 30_000 });
  const open = page.getByRole('button', { name: /Submit Payment Proof/ });
  await open.waitFor({ timeout: 20_000 }).catch(() => {
    throw new Error('No "Submit Payment Proof" button: the member must owe fees and have no proof under review (reseed).');
  });
  await open.click();

  step('attach a screenshot and submit');
  const submit = page.getByRole('button', { name: /Submit Proof for Verification/ });
  await submit.waitFor();
  const [chooser] = await Promise.all([
    page.waitForEvent('filechooser'),
    page.getByRole('button', { name: /Attach payment screenshot/ }).click(),
  ]);
  await chooser.setFiles(proofFile);
  await page.getByText(/Receipt attached/).waitFor();
  await submit.click();

  step('sheet closes and the page confirms');
  await submit.waitFor({ state: 'detached', timeout: 20_000 });
  await page.getByText(/Payment proof sent/).waitFor({ timeout: 10_000 });
  await page.getByText(/Your payment proof is with the gym/).waitFor({ timeout: 10_000 });
  console.log('PASS: proof sheet closed after submit and the page shows it under review');
} catch (err) {
  const shot = join(tmpdir(), 'repsi-proof-sheet-failure.png');
  await page.screenshot({ path: shot }).catch(() => {});
  const tree = await page.locator('body').ariaSnapshot().catch(() => '(unavailable)');
  console.error(`FAIL: ${err.message}\nScreenshot: ${shot}\nAccessibility tree:\n${tree}`);
  process.exitCode = 1;
} finally {
  await browser.close();
}
