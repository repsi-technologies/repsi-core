import { expect, test } from "@playwright/test";

import { API, apiToken, bearer, openPay, seed } from "./helpers";

// Central checkout (repsi.app/pay). The e2e API has SAAS_BILLING_ENABLED=true and no Cashfree credentials,
// so these cover sign-in, server-side pricing, roles and handoff; a real sandbox payment is a manual check.

test("owner picks extras and the server prices them", async ({ page, request }) => {
  await openPay(page, request, seed().accounts.owner);
  await expect(page.getByRole("heading", { name: "Free trial" })).toBeVisible();
  await page.getByRole("link", { name: "Choose a plan" }).click();
  await expect(page).toHaveURL(/\/pay\/subscribe/);
  const plan = page.getByRole("region", { name: "Your plan" });
  await expect(plan.getByRole("button", { name: "Pay ₹299" })).toBeVisible();

  await page.getByRole("checkbox", { name: "CRM and leads" }).check({ force: true });
  await page.getByRole("button", { name: "Add one: 50 more members" }).click();
  await page.getByRole("button", { name: "Add one: 50 more members" }).click();
  await expect(plan).toContainText("150 members");
  await expect(plan.getByRole("button", { name: "Pay ₹696" })).toBeVisible(); // 299 + 199 + 2 × 99

  await page.getByRole("radio", { name: /1 year/ }).click();
  await expect(plan.getByRole("button", { name: /Pay ₹5,4/ })).toBeVisible();
  await plan.getByRole("button", { name: /^Pay/ }).click();
  // No provider credentials on the e2e stack: the order is refused, nothing is charged.
  await expect(page.getByRole("main").getByRole("alert")).toContainText("not configured");
});

test("the choice made on the public pricing page reaches checkout", async ({ page, request }) => {
  await page.goto("/pricing");
  await page.getByRole("radio", { name: /Monthly/ }).click();
  await page.getByRole("checkbox", { name: "Diet plans" }).check({ force: true });
  // Sign-up opens the app; don't leave for the real one in a test.
  await page.route("**/signup*", (route) => route.abort());
  await page.getByRole("link", { name: "Start 14-day Free Trial" }).click();
  await openPay(page, request, seed().accounts.owner);
  await expect(page.getByRole("heading", { name: "Free trial" })).toBeVisible(); // signed in before leaving
  await page.goto("/pay/subscribe");
  await expect(page.getByRole("checkbox", { name: "Diet plans" })).toBeChecked();
  await expect(page.getByRole("button", { name: "Pay ₹448" })).toBeVisible();
});

test("public pages stay light whatever theme the app uses", async ({ page }) => {
  await page.addInitScript(() => localStorage.setItem("repsi-theme", "midnight"));
  for (const path of ["/", "/pricing", "/features"]) {
    await page.goto(path);
    await expect(page.locator("html")).toHaveClass(/(^|\s)light(\s|$)/);
    await expect(page.locator("html")).not.toHaveClass(/midnight/);
  }
});

test("signed-out visitors are asked to sign in", async ({ page }) => {
  await page.goto("/pay");
  await expect(page.getByRole("heading", { name: "Sign in to manage billing" })).toBeVisible();
  await expect(page.getByRole("link", { name: "Open the REPSI app" })).toHaveAttribute("href", "https://my.repsi.app/settings");
});

test("staff cannot create orders", async ({ request }) => {
  const { staff } = seed().accounts;
  const token = await apiToken(request, staff);
  const res = await request.post(`${API}/saas-billing/orders`, {
    headers: bearer(token),
    data: { plan_code: "flex", billing_cycle: "monthly", currency: "INR", idempotency_key: "e2e-staff-attempt" },
  });
  expect(res.status()).toBe(403);
});

test("app handoff link signs in once and is then rejected", async ({ page, request }) => {
  const token = await apiToken(request, seed().accounts.owner);
  const res = await request.post(`${API}/saas-billing/handoff`, { headers: bearer(token) });
  expect(res.status()).toBe(200);
  const handoff = new URL((await res.json()).url).searchParams.get("t")!;
  await page.goto(`/pay?t=${handoff}`);
  await expect(page.getByRole("heading", { name: "Free trial" })).toBeVisible();
  await expect(page).toHaveURL(/\/pay$/); // token removed from the address bar
  const reuse = await request.post(`${API}/saas-billing/handoff/consume`, { data: { token: handoff } });
  expect(reuse.status()).toBe(401);
});

test("failed page offers a retry", async ({ page }) => {
  await page.goto("/pay/failed?order=rps_00000000000000000000000000000000");
  await expect(page.getByRole("heading", { name: "Payment not completed" })).toBeVisible();
  await expect(page.getByRole("link", { name: "Try again" })).toHaveAttribute("href", "/pay/subscribe");
});
