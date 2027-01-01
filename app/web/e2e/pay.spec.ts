import { expect, test } from "@playwright/test";

import { API, apiToken, bearer, openAdmin, openPay, seed } from "./helpers";

const SHOTS = process.env.E2E_SHOTS;

// Central checkout (repsi.app/pay). The e2e API has SAAS_BILLING_ENABLED=true and no Cashfree credentials,
// so these cover sign-in, server-side pricing, roles and handoff; a real sandbox payment is a manual check.

test("owner picks a plan and branches and the server prices them", async ({ page, request }) => {
  await openPay(page, request, seed().accounts.owner);
  await expect(page.getByRole("heading", { name: "Free trial" })).toBeVisible();
  await page.getByRole("link", { name: "Choose a plan" }).click();
  await expect(page).toHaveURL(/\/pay\/subscribe/);
  const plan = page.getByRole("region", { name: "Your plan" });
  await expect(plan.getByRole("button", { name: "Pay ₹798" })).toBeVisible(); // 299 + 499 setup, once
  await expect(plan).toContainText("One-time setup");
  await expect(plan).toContainText("After that it's ₹299 every month");
  await expect(page.getByLabel("Number of branches")).toHaveCount(0); // Basic has one branch

  await plan.getByRole("button", { name: "Choose Growth" }).click();
  await expect(page.getByRole("radio", { name: "Growth" })).toBeChecked();
  await expect(plan.getByRole("button", { name: "Pay ₹499" })).toBeVisible();
  await expect(plan).not.toContainText("setup");
  await page.getByRole("button", { name: "One more branch" }).click();
  await page.getByRole("button", { name: "One more branch" }).click();
  await expect(plan).toContainText("Unlimited members, 30 trainers, 30 staff");
  await expect(plan.getByRole("button", { name: "Pay ₹1,197" })).toBeVisible(); // 499 + 2 × 349

  await page.getByRole("radio", { name: "Yearly" }).click();
  await expect(plan.getByRole("button", { name: "Pay ₹11,997" })).toBeVisible(); // 4,999 + 2 × 3,499
  await plan.getByRole("button", { name: /^Pay/ }).click();
  // No provider credentials on the e2e stack: the order is refused, nothing is charged.
  await expect(page.getByRole("main").getByRole("alert")).toContainText("not configured");
});

test("the plan chosen on the public pricing page reaches checkout", async ({ page, request }) => {
  await page.goto("/pricing");
  await page.getByRole("radio", { name: "Monthly" }).click();
  // Sign-up opens the app; don't leave for the real one in a test.
  await page.route("**/signup*", (route) => route.abort());
  await page.getByRole("link", { name: "Try Pro free" }).click();
  await openPay(page, request, seed().accounts.owner);
  await expect(page.getByRole("heading", { name: "Free trial" })).toBeVisible(); // signed in before leaving
  await page.goto("/pay/subscribe");
  await expect(page.getByRole("radio", { name: "Pro" })).toBeChecked();
  await expect(page.getByRole("button", { name: "Pay ₹999" })).toBeVisible();
});

test("visitors see prices in their own currency and can change it", async ({ browser }) => {
  for (const [timezoneId, price] of [["America/New_York", "$39"], ["Europe/London", "£29"], ["Asia/Kolkata", "₹499"]]) {
    const context = await browser.newContext({ baseURL: "http://localhost:3000", timezoneId });
    const page = await context.newPage();
    await page.goto("/pricing");
    await page.getByRole("radio", { name: "Monthly" }).click();
    await expect(page.getByRole("listitem").filter({ hasText: "Try Growth free" }).last()).toContainText(price);
    await page.getByLabel("Currency").selectOption("EUR");
    await expect(page.getByRole("listitem").filter({ hasText: "Try Growth free" }).last()).toContainText("€35");
    await context.close();
  }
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
  await expect(page.getByRole("link", { name: "Open the Repsi app" })).toHaveAttribute("href", "https://my.repsi.app/settings");
});

test("staff cannot create orders", async ({ request }) => {
  const { staff } = seed().accounts;
  const token = await apiToken(request, staff);
  const res = await request.post(`${API}/saas-billing/orders`, {
    headers: bearer(token),
    data: { plan_code: "basic_v2", billing_cycle: "monthly", currency: "INR", idempotency_key: "e2e-staff-attempt" },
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

test("when the payment page can't open, the owner reads why and trying again starts afresh", async ({ page, request }) => {
  const keys: string[] = [];
  await page.route("**/saas-billing/orders", async (route) => {
    keys.push(route.request().postDataJSON().idempotency_key);
    await route.fulfill({
      status: 503,
      headers: { "access-control-allow-origin": "http://localhost:3000", "access-control-allow-credentials": "true" },
      json: { detail: { error_code: "PROVIDER_UNAVAILABLE", message: "We couldn't open the payment page, and nothing was charged." } },
    });
  });
  await openPay(page, request, seed().accounts.owner);
  await expect(page.getByRole("heading", { name: "Free trial" })).toBeVisible(); // signed in before leaving
  await page.goto("/pay/subscribe");
  const pay = page.getByRole("button", { name: "Pay ₹798" });
  await pay.click();
  await expect(page.getByRole("main").getByRole("alert")).toContainText("nothing was charged");
  await pay.click();
  await expect.poll(() => keys.length).toBe(2);
  // The first order is closed for good, so using its key again would only bring the failed order back.
  expect(keys[1]).not.toBe(keys[0]);
  await expect(page.getByRole("link", { name: /Email us/ })).toHaveCount(0); // a short problem: trying again is right
});

test("when the provider takes no payments, the owner can email us the plan they chose", async ({ page, request }) => {
  await page.route("**/saas-billing/orders", (route) => route.fulfill({
    status: 503,
    headers: { "access-control-allow-origin": "http://localhost:3000", "access-control-allow-credentials": "true" },
    json: { detail: { error_code: "PAYMENTS_NOT_ENABLED", message: "Online payment isn't ready on Repsi yet, and nothing was charged." } },
  }));
  await openPay(page, request, seed().accounts.owner);
  await expect(page.getByRole("heading", { name: "Free trial" })).toBeVisible();
  await page.goto("/pay/subscribe");
  await page.getByRole("radio", { name: "Growth" }).click();
  await page.getByRole("button", { name: "Pay ₹499" }).click();
  await expect(page.getByRole("main").getByRole("alert")).toContainText("nothing was charged");
  const email = decodeURIComponent((await page.getByRole("link", { name: "Email us to start Growth" }).getAttribute("href"))!);
  expect(email).toContain("mailto:contact@repsi.app");
  expect(email).toContain("Plan: Growth, monthly");
  expect(email).toContain("₹499");
  if (SHOTS) await page.screenshot({ path: `${SHOTS}/pay-email.png` });
  await page.getByRole("radio", { name: "Basic" }).click(); // the offer belongs to the choice that was refused
  await expect(page.getByRole("link", { name: /Email us/ })).toHaveCount(0);
});

test("the super admin sees that payments are not working and can check again", async ({ page, request }) => {
  await openAdmin(page, request);
  await page.goto("/superadmin/health");
  const payments = page.getByRole("main").filter({ hasText: "Online payments (Cashfree)" });
  await expect(payments).toContainText("No keys"); // the e2e API has none
  await page.getByRole("button", { name: "Check now" }).click();
  await expect(payments).toContainText("CASHFREE_APP_ID or CASHFREE_SECRET_KEY is empty");

  // What it says when Cashfree has the account switched off, and once it is on.
  const reply = (working: boolean, reason: string | null) => ({
    headers: { "access-control-allow-origin": "http://localhost:3000", "access-control-allow-credentials": "true" },
    json: { configured: true, environment: "production", working, last_tried_at: "2027-01-01T07:38:00Z", reason, message: "Cashfree (production) opened a one-rupee payment page." },
  });
  let on = false;
  await page.route("**/system/payments/check", (route) => route.request().method() === "OPTIONS" ? route.continue()
    : route.fulfill(on ? reply(true, null) : reply(false, "Cashfree POST orders failed: HTTP 400 transactions are not enabled for your payment gateway account")));
  await page.getByRole("button", { name: "Check now" }).click();
  await expect(payments).toContainText("Cashfree has payments switched off for this account");
  if (SHOTS) await page.screenshot({ path: `${SHOTS}/payments-off.png` });
  on = true;
  await page.getByRole("button", { name: "Check now" }).click();
  await expect(payments).toContainText("Working");
  await expect(payments).not.toContainText("switched off");
});
