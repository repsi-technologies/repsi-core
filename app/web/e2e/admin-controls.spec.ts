import { expect, test, type Page } from "@playwright/test";

import { API, apiToken, bearer, openPay, seed } from "./helpers";

const SHOTS = process.env.E2E_SHOTS;
const shot = async (page: Page, name: string) => { if (SHOTS) await page.screenshot({ path: `${SHOTS}/${name}.png` }); };

/** Opens the control center the way a super admin does: with a one-time code from the app. */
async function openAdmin(page: Page, request: Parameters<typeof apiToken>[0]) {
  const token = await apiToken(request, seed().accounts.superadmin);
  const res = await request.post(`${API}/auth/handoff`, { headers: bearer(token) });
  expect(res.status(), await res.text()).toBe(200);
  await page.goto(`/login?redirect=%2Fsuperadmin%2Fusers#handoff=${(await res.json()).code}`);
  await expect(page).toHaveURL(/\/superadmin\/users$/);
}

/** The seed names gyms by slug; the control center opens them by id. */
async function gymId(request: Parameters<typeof apiToken>[0], who: "owner" | "other_owner") {
  const res = await request.get(`${API}/auth/me`, { headers: bearer(await apiToken(request, seed().accounts[who])) });
  return (await res.json()).workspace_id as string;
}

test("a super admin turns one tool off for one gym, with a reason, and on again", async ({ page, request }) => {
  await openAdmin(page, request);
  await page.goto(`/superadmin/gyms/${await gymId(request, "other_owner")}`);
  await page.getByRole("tab", { name: "Tools" }).or(page.getByRole("button", { name: "Tools", exact: true })).click();
  const crm = page.getByRole("switch", { name: /^CRM/ });
  await expect(crm).toBeChecked();
  await crm.click();
  const dialog = page.getByRole("dialog");
  await expect(dialog.getByRole("button", { name: "Turn off" })).toBeDisabled(); // needs a reason
  await dialog.getByLabel(/Reason/).fill("Asked to pause it");
  await dialog.getByRole("button", { name: "Turn off" }).click();
  await expect(crm).not.toBeChecked();
  await expect(page.getByText(/Turned off on .*Asked to pause it/)).toBeVisible();
  await shot(page, "admin-tools");

  const owner = bearer(await apiToken(request, seed().accounts.other_owner));
  expect((await request.get(`${API}/crm/leads`, { headers: owner })).status()).toBe(403);

  await crm.click();
  await dialog.getByLabel(/Reason/).fill("They want it back");
  await dialog.getByRole("button", { name: "Turn on" }).click();
  await expect(crm).toBeChecked();
});

test("the website tab blocks and restores one gym's site", async ({ page, request }) => {
  await openAdmin(page, request);
  await page.goto(`/superadmin/gyms/${await gymId(request, "owner")}`);
  await page.getByRole("tab", { name: "Website" }).or(page.getByRole("button", { name: "Website", exact: true })).click();
  await page.getByRole("button", { name: "Block website" }).click();
  await page.getByRole("dialog").getByLabel(/Reason/).fill("Copied photos");
  await page.getByRole("dialog").getByRole("button", { name: "Block website" }).click();
  await expect(page.getByText("Copied photos")).toBeVisible();
  await shot(page, "admin-website");
  await page.getByRole("button", { name: "Restore website" }).click();
  await page.getByRole("dialog").getByLabel(/Reason/).fill("Photos replaced");
  await page.getByRole("dialog").getByRole("button", { name: "Restore website" }).click();
  await expect(page.getByRole("button", { name: "Block website" })).toBeVisible();
});

test("a coupon made by the super admin takes money off at checkout", async ({ page, request, browser }) => {
  await openAdmin(page, request);
  await page.goto("/superadmin/payments");
  await page.getByRole("tab", { name: /Coupons/ }).or(page.getByRole("button", { name: "Coupons", exact: true })).click();
  await page.getByRole("button", { name: "New coupon" }).click();
  const dialog = page.getByRole("dialog");
  await dialog.getByLabel("Code").fill("welcome50");
  await dialog.getByLabel("Value").fill("50");
  await dialog.getByRole("button", { name: "Create" }).click();
  await expect(page.getByText("WELCOME50")).toBeVisible();
  await shot(page, "admin-coupons");

  const context = await browser.newContext({ baseURL: "http://localhost:3000" });
  const pay = await context.newPage();
  await openPay(pay, request, seed().accounts.owner);
  await expect(pay.getByRole("heading", { name: "Free trial" })).toBeVisible(); // signed in before leaving
  await pay.goto("/pay/subscribe");
  const plan = pay.getByRole("region", { name: "Your plan" });
  await expect(plan.getByRole("button", { name: "Pay ₹798" })).toBeVisible();
  await plan.getByLabel("Coupon code").fill("nope123");
  await plan.getByRole("button", { name: "Apply" }).click();
  await expect(plan.getByText("This coupon code isn't valid.")).toBeVisible();
  await expect(plan.getByRole("button", { name: "Pay ₹798" })).toBeVisible();
  await plan.getByLabel("Coupon code").fill("welcome50");
  await plan.getByRole("button", { name: "Apply" }).click();
  await expect(plan.getByText("Coupon WELCOME50")).toBeVisible();
  await expect(plan.getByRole("button", { name: "Pay ₹399" })).toBeVisible();
  await shot(pay, "pay-coupon");
  await plan.getByRole("button", { name: "Remove" }).click();
  await expect(plan.getByRole("button", { name: "Pay ₹798" })).toBeVisible();
  await context.close();
});

test("changing a plan changes what the business really has", async ({ page, request }) => {
  await openAdmin(page, request);
  await page.goto("/superadmin/subscriptions");
  const row = page.getByRole("row").filter({ hasText: `/${seed().beta}` });
  await expect(row).toContainText("Free trial");
  await row.getByRole("button", { name: "Plan", exact: true }).click();
  const dialog = page.getByRole("dialog", { name: "Change plan" });
  await expect(dialog.getByRole("radio")).toHaveCount(3);
  await dialog.getByRole("radio", { name: /Pro, ₹999 a month/ }).check();
  await dialog.getByLabel("Paid for").selectOption("annual");
  await expect(dialog.getByRole("radio", { name: /Pro, ₹9,999 a year/ })).toBeChecked();
  await dialog.getByLabel("Reason").fill("Paid by bank transfer");
  await shot(page, "admin-change-plan");
  const said = new Promise<string>((resolve) => page.once("dialog", async (d) => { resolve(d.message()); await d.accept(); }));
  await dialog.getByRole("button", { name: "Change plan" }).click();
  expect(await said).toMatch(/is on Pro until \d+ \w+ \d{4}\./);
  await expect(row).toContainText("Pro");
  await expect(row).toContainText("Paid yearly");
  await expect(row).toContainText("Unlimited");

  // The owner has it too, and pressing it again only explains.
  const owner = bearer(await apiToken(request, seed().accounts.other_owner));
  const real = await (await request.get(`${API}/saas-billing/subscription`, { headers: owner })).json();
  expect(real.status).toBe("active");
  await row.getByRole("button", { name: "Plan", exact: true }).click();
  await expect(dialog.getByText(/paid until/)).toBeVisible();
  await dialog.getByLabel("Reason").fill("Pressed twice");
  await dialog.getByRole("button", { name: "Change plan" }).click();
  await expect(dialog.getByRole("alert")).toContainText("already on Pro");
  await page.setViewportSize({ width: 390, height: 800 });
  await shot(page, "admin-change-plan-phone");
});

test("limits, free days, suspend and restore change what the business really has", async ({ page, request }) => {
  const admin = bearer(await apiToken(request, seed().accounts.superadmin));
  const owner = bearer(await apiToken(request, seed().accounts.other_owner));
  const id = await gymId(request, "other_owner");
  const basic = await request.post(`${API}/superadmin/subscriptions/gyms/${id}/change-plan`, { headers: admin, data: { plan_code: "basic_v2", reason: "Smaller plan" } });
  expect(basic.status(), await basic.text()).toBe(200);
  const addPlan = async (name: string) => (await request.post(`${API}/memberships/plans`, { headers: owner, data: { name, price: 500, duration_days: 30 } })).status();

  await openAdmin(page, request);
  await page.goto("/superadmin/subscriptions");
  const row = page.getByRole("row").filter({ hasText: `/${seed().beta}` });
  const dialog = page.getByRole("dialog");
  const press = async (button: string) => {
    const said = new Promise<string>((resolve) => page.once("dialog", async (d) => { resolve(d.message()); await d.accept(); }));
    await dialog.getByRole("button", { name: button, exact: true }).click();
    return said;
  };

  await row.getByTitle("Limits").click();
  await dialog.getByLabel("Members").fill("150");
  await dialog.getByLabel("Reason").fill("Agreed 50 more");
  await shot(page, "admin-limits");
  expect(await press("Save limits")).toContain("Limits saved");
  await expect(row).toContainText("/ 150");

  await row.getByTitle("Free access").click();
  await dialog.getByLabel("Free days").fill("30");
  await dialog.getByLabel("Reason").fill("Sorry for the delay");
  await expect(dialog.getByText(/keeps its paid plan/)).toBeVisible();
  await shot(page, "admin-free-days");
  expect(await press("Give free access")).toMatch(/has Basic until \d+ \w+ \d{4}\./);

  await row.getByTitle("Suspend").click();
  await dialog.getByLabel("Reason").fill("Payment disputed");
  await shot(page, "admin-suspend");
  expect(await press("Suspend")).toContain("Suspended.");
  await expect(row.getByText("suspended")).toBeVisible();
  expect(await addPlan("While suspended")).toBe(402);

  await row.getByTitle("Restore").click();
  await dialog.getByLabel("Reason").fill("Settled");
  expect(await press("Restore")).toContain("It is back on Basic.");
  await expect(row.getByText("suspended")).toHaveCount(0);
  expect([200, 201]).toContain(await addPlan("After restoring"));
});

test("the subscriptions page names every gym, finds one, gives free access for good and keeps the history", async ({ page, request }) => {
  await openAdmin(page, request);
  await page.goto("/superadmin/subscriptions");
  const row = (slug: string) => page.getByRole("row").filter({ hasText: `/${slug}` });
  await expect(row(seed().alpha)).toContainText(/Members: \d+ \/ (\d+|Unlimited)/);
  await expect(row(seed().beta)).toBeVisible();

  await page.getByPlaceholder(/Search by gym name/).fill(seed().beta);
  await page.keyboard.press("Enter");
  await expect(row(seed().alpha)).toHaveCount(0);
  await expect(row(seed().beta)).toBeVisible();

  const admin = bearer(await apiToken(request, seed().accounts.superadmin));
  const id = await gymId(request, "other_owner");
  const free = await request.post(`${API}/superadmin/subscriptions/gyms/${id}/complimentary`, { headers: admin, data: { is_indefinite: true, reason: "Partner gym" } });
  expect(free.status(), await free.text()).toBe(200);
  await page.reload();
  await row(seed().beta).getByRole("button").last().click();
  await expect(page.getByText("Lifetime free: Partner gym", { exact: true })).toBeVisible();
  await shot(page, "admin-subscriptions");
});

test("an AI answer a member reports is reviewed in the support center", async ({ page, request }) => {
  const report = { feature: "coach", reason: "unsafe", answer: "Keep lifting through sharp pain.", details: "This is bad advice" };
  const member = bearer(await apiToken(request, seed().accounts.member));
  expect((await request.post(`${API}/ai/answer-reports`, { headers: member, data: report })).status()).toBe(201);
  // The gym's owner can't read it.
  const owner = bearer(await apiToken(request, seed().accounts.owner));
  expect((await request.get(`${API}/ai/admin/answer-reports`, { headers: owner })).status()).toBe(403);

  await openAdmin(page, request);
  await page.goto("/superadmin/support");
  await expect(page.getByRole("heading", { name: "Reported AI answers (1 to review)" })).toBeVisible();
  await expect(page.getByText(report.answer)).toBeVisible();
  await expect(page.getByText(report.details)).toBeVisible();
  await shot(page, "admin-ai-reports");
  await page.getByLabel("Note (optional)").fill("Prompt changed");
  await page.getByRole("button", { name: "Mark as reviewed" }).click();
  await expect(page.getByText("Nothing to review.")).toBeVisible();
  await page.getByLabel("Show").selectOption("reviewed");
  await expect(page.getByText("Note: Prompt changed")).toBeVisible();
});

test("the public pages give the right contact address", async ({ page }) => {
  for (const path of ["/privacy", "/terms", "/delete-account"]) {
    await page.goto(path);
    await expect(page.getByRole("link", { name: "contact@repsi.app" }).first()).toBeVisible();
    await expect(page.getByText("support@repsi.app")).toHaveCount(0);
    await shot(page, `public${path.replace("/", "-")}`);
  }
});

test("a super admin adds many shop products from a sheet, and sending it again adds none twice", async ({ page, request }) => {
  await openAdmin(page, request);
  await page.goto("/superadmin/shop");
  const dialog = page.getByRole("dialog");
  const rows = ["Title\tBrand\tCategory\tPrice\tLink", "Sheet whey 1kg\tNutrabay\tsupplements\t₹1,999\thttps://partner.example.com/whey?ref=repsi",
    "Sheet creatine\tNutrabay\tsupplements\t₹499\thttps://partner.example.com/creatine?ref=repsi"];

  await page.getByRole("button", { name: "Add many" }).click();
  await dialog.getByLabel(/Products/).fill(rows.join("\n").replace("https://partner.example.com/creatine", "http://partner.example.com/creatine"));
  await expect(dialog.getByText("Row 3: the link must start with https://")).toBeVisible();
  await expect(dialog.getByRole("button", { name: /^Add \d* ?products$/ })).toBeDisabled();
  await dialog.getByLabel(/Products/).fill(rows.join("\n"));
  await shot(page, "admin-shop-many");
  await dialog.getByRole("button", { name: "Add 2 products" }).click();
  await expect(page.getByText("2 added", { exact: true })).toBeVisible();
  await expect(page.getByText("Sheet whey 1kg").first()).toBeVisible();

  await page.getByRole("button", { name: "Add many" }).click();
  await dialog.getByLabel(/Products/).fill(rows.join("\n"));
  await dialog.getByRole("button", { name: "Add 2 products" }).click();
  await expect(page.getByText("0 added, 2 already in the shop")).toBeVisible();

  const shopper = bearer(await apiToken(request, seed().accounts.independent));
  const offers = await (await request.get(`${API}/shop/offers?search=sheet`, { headers: shopper })).json();
  expect(offers.map((o: { title: string }) => o.title).sort()).toEqual(["Sheet creatine", "Sheet whey 1kg"]);
});
