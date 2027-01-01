import { expect, test } from "@playwright/test";

import { API, apiToken, bearer, openAdmin, seed } from "./helpers";

const SHOTS = process.env.E2E_SHOTS;

test("visits and presses on the website show in Costs and traffic", async ({ page, request }) => {
  const admin = bearer(await apiToken(request, seed().accounts.superadmin));
  const site = async () => (await (await request.get(`${API}/superadmin/control/costs`, { headers: admin })).json()).site;
  const presses = (s: { clicks: { name: string; presses: number }[] }, name: string) => s.clicks.find((c) => c.name === name)!.presses;
  const before = await site();

  await page.route("https://my.repsi.app/**", (r) => r.fulfill({ body: "app" })); // never leave the test stack
  // A visit is counted once the page's scripts run, which on a slow machine is after it has loaded.
  const visits = async () => (await site()).visits;
  await page.goto("/pricing?utm_source=e2e-poster");
  await expect.poll(visits).toBe(before.visits + 1);
  await page.goto("/contact");
  await expect.poll(visits).toBe(before.visits + 2);
  await page.getByLabel("Your name").fill("Asha");
  await page.evaluate(() => { window.open = () => null; });
  await page.getByRole("button", { name: "Send on WhatsApp" }).click();
  await page.locator('a[href="/signup"]:visible').first().click();

  await expect.poll(async () => presses(await site(), "start_free")).toBe(presses(before, "start_free") + 1);
  const after = await site();
  expect(after.visits).toBe(before.visits + 2);
  expect(presses(after, "contact")).toBe(presses(before, "contact") + 1);
  expect(after.sources).toContainEqual({ source: "e2e-poster", visits: 1 });
  expect((await page.context().cookies()).filter((c) => /visitor|track/i.test(c.name))).toEqual([]);

  await page.unroute("https://my.repsi.app/**");
  await openAdmin(page, request);
  await page.goto("/superadmin/dashboard");
  await expect(page).toHaveURL(/\/superadmin\/overview$/);
  await page.getByRole("link", { name: "Costs and traffic" }).last().click();
  await expect(page.getByRole("heading", { level: 1, name: "Costs and traffic" })).toBeVisible();
  for (const name of ["From visitor to customer", "Gemini cost per day", "Fast2SMS", "Visitors per day", "Messages sent per day", "What is left each month"])
    await expect(page.getByRole("heading", { name, exact: true })).toBeVisible();

  await page.getByRole("button", { name: "Fast2SMS settings" }).click();
  const dialog = page.getByRole("dialog");
  await dialog.getByLabel(/Warn me/).fill("-5");
  await expect(dialog.getByRole("button", { name: "Save" })).toBeDisabled();
  await dialog.getByLabel(/Warn me/).fill("250");
  await dialog.getByLabel(/Price of one/).fill("0.3");
  await dialog.getByRole("button", { name: "Save" }).click();
  await expect(dialog).toBeHidden();
  const saved = await (await request.get(`${API}/superadmin/control/costs`, { headers: admin })).json();
  expect([saved.fast2sms.rate_inr, saved.fast2sms.wallet.low_limit_inr]).toEqual([0.3, 250]);
  if (SHOTS) await page.screenshot({ path: `${SHOTS}/costs.png`, fullPage: true });
});
