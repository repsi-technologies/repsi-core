// End-user walk through the Nutrition tab in an optimized (dart2js) web build:
// search and add a single dish, upload a meal photo, scan with the back and the front camera,
// act on the protein tip, build and log a recipe, and open the BMI speedometer.
//
// Needs, all local (never production):
//   1. API on a scratch DB, seeded:  python -m scripts.e2e_seed --out <accounts.json>
//      With no GEMINI_API_KEY the scan answers "couldn't recognise"; stub ai_core.run for
//      feature "food_photo" to see the review sheet (any dishes from the catalog).
//   2. flutter build web --release --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
//   3. python tool/serve_web.py 5180
// Run from the repo root:  ACCOUNTS=<accounts.json> PHOTO=<a food .jpg> node app/mobile/tool/e2e/nutrition_test.mjs
// Optional: APP_URL, HEADED=1, CHROMIUM=<browser executable>, SHOTS=<folder for screenshots>
import { readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { chromium } from 'playwright';

const appUrl = process.env.APP_URL ?? 'http://localhost:5180';
if (!process.env.ACCOUNTS || !process.env.PHOTO) throw new Error('Set ACCOUNTS and PHOTO');
const { independent } = JSON.parse(readFileSync(process.env.ACCOUNTS, 'utf8')).accounts;
const shots = process.env.SHOTS ?? tmpdir();

const browser = await chromium.launch({ headless: !process.env.HEADED, executablePath: process.env.CHROMIUM || undefined });
const page = await browser.newPage({ viewport: { width: 420, height: 900 } });
const step = (msg) => console.log(`- ${msg}`);
const shot = (name) => page.screenshot({ path: join(shots, `nutrition-${name}.png`) });
const btn = (name, exact = false) => page.getByRole('button', { name, exact });

/** Types like a person (focus, then keys), so Flutter's onChanged fires. */
async function typeInto(box, text) {
  await box.click();
  await box.pressSequentially(text, { delay: 25 });
}

/** Opens a photo source and answers the browser's file chooser; returns the input's capture attribute. */
async function choosePhoto(trigger) {
  const [chooser] = await Promise.all([page.waitForEvent('filechooser', { timeout: 15_000 }), trigger()]);
  const capture = await chooser.element().getAttribute('capture');
  await chooser.setFiles(process.env.PHOTO);
  return capture;
}

async function addScannedMeal(label) {
  await page.getByText('On your plate').waitFor({ timeout: 30_000 });
  await shot(`${label}-review`);
  await btn(/^Add 3 · \d+ kcal/).click();
  await page.getByText('On your plate').waitFor({ state: 'detached', timeout: 20_000 });
}

try {
  await page.goto(`${appUrl}/auth/login`);
  const placeholder = page.locator('flt-semantics-placeholder');
  await placeholder.waitFor({ state: 'attached', timeout: 60_000 });
  await placeholder.evaluate((el) => el.click());

  step('sign in as the seeded independent user and open Nutrition');
  await btn('Sign in with email and password').click();
  const boxes = page.getByRole('textbox');
  await boxes.nth(1).waitFor();
  await typeInto(boxes.nth(0), independent.email);
  await typeInto(boxes.nth(1), independent.password);
  await btn('Sign in', true).click();
  await btn('Nutrition', true).click({ timeout: 30_000 });
  await btn('Search foods').waitFor({ timeout: 20_000 });
  await shot('1-empty-diary');

  step('Search tab: find a single idiyappam and add it');
  await btn(/Search foods/).click();
  await typeInto(page.getByRole('textbox').first(), 'idiyappam');
  const one = btn(/Idiyappam \(1 piece\)/).first();
  await one.waitFor({ timeout: 15_000 });
  await shot('2-search');
  await one.click();
  await btn(/^Add to /).click();
  await page.getByText(/Added Idiyappam \(1 piece\)/).first().waitFor({ timeout: 15_000 });

  step('Upload a meal photo from the gallery');
  await btn(/^Diary/).click();
  const uploadCapture = await choosePhoto(() => btn('Upload', true).click());
  if (uploadCapture !== null) throw new Error(`upload should not force a camera, got capture=${uploadCapture}`);
  await addScannedMeal('3-upload');

  step('Scan with the back camera');
  await btn('Scan meal', true).click();
  const back = await choosePhoto(() => btn(/Back camera/).click());
  if (back !== 'environment') throw new Error(`back camera should use capture=environment, got ${back}`);
  await addScannedMeal('4-back-camera');

  step('Scan with the front camera');
  await btn('Scan meal', true).click();
  const front = await choosePhoto(() => btn(/Front camera/).click());
  if (front !== 'user') throw new Error(`front camera should use capture=user, got ${front}`);
  await addScannedMeal('5-front-camera');

  step('Diary shows the logged dishes and a tip');
  // Flutter merges a card's text into one group label, so read the accessibility tree as text.
  const tree = async () => page.locator('body').ariaSnapshot();
  await page.waitForFunction(() => document.body.innerText.length > 0);
  let snap = await tree();
  for (let i = 0; i < 20 && !snap.includes('Coconut Chutney'); i++) {
    await page.waitForTimeout(500);
    snap = await tree();
  }
  if (!/Protein is low|On track|Protein goal hit|over today|Fat is running high|Drink some water/.test(snap)) {
    throw new Error('no nutrition tip shown');
  }
  await shot('6-diary-after');
  if (snap.includes('Protein is low')) {
    step('act on the low-protein tip');
    await page.getByRole('checkbox', { name: /· \d+g$/ }).first().click();
    await btn(/^Add to /).click();
    await page.getByText(/ Added .+ kcal$/).first().waitFor({ timeout: 15_000 });
  }

  step('Meals & Recipes: build a recipe and log one serving');
  await btn('Meals, recipes & day plans').click();
  await page.getByRole('tab', { name: /Recipes/ }).click();
  await btn('Create', true).click();
  await page.getByText('New recipe').waitFor();
  await typeInto(page.getByRole('textbox').first(), 'Egg curry pot');
  await btn('Add', true).click();
  await typeInto(page.getByRole('textbox').last(), 'boiled egg');
  await btn(/Boiled Egg \(Whole\)/).first().click();
  await btn('More', true).first().click();
  await shot('7-recipe-builder');
  await btn('Save', true).click();
  await page.getByRole('group', { name: /Egg curry pot/ }).first().waitFor({ timeout: 15_000 });
  await btn('Log it', true).first().click();
  await btn(/^Log \d+ kcal/).click();
  await page.getByText(/Logged "Egg curry pot"/).first().waitFor({ timeout: 15_000 });
  await shot('8-recipes');
  await btn('Back', true).click();

  step('BMI speedometer in the calculator');
  await btn('Calorie Calculator').click({ timeout: 15_000 });
  await page.getByText(/Healthy weight for your height/).waitFor({ timeout: 15_000 });
  await page.waitForTimeout(1600); // let the needle settle
  await shot('9-bmi');
  console.log(`PASS: nutrition tab end-user walk-through (screenshots in ${shots})`);
} catch (err) {
  await shot('failure').catch(() => {});
  const tree = await page.locator('body').ariaSnapshot().catch(() => '(unavailable)');
  console.error(`FAIL: ${err.message}\nAccessibility tree:\n${tree}`);
  process.exitCode = 1;
} finally {
  await browser.close();
}
