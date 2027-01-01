import { expect, test } from "@playwright/test";

import { API, adminAuth } from "./helpers";

test("visits and presses on the website are counted for Costs and traffic", async ({ page, request }) => {
  const admin = await adminAuth(request);
  const site = async () => (await (await request.get(`${API}/superadmin/control/costs`, admin)).json()).site;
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
});
