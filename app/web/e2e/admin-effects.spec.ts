import { expect, test, type Page } from "@playwright/test";

import { API, adminAuth, apiToken, bearer, openPay, seed } from "./helpers";

// What the platform team does in the app (my.repsi.app/admin), as seen on this site.

const SHOTS = process.env.E2E_SHOTS;
const shot = async (page: Page, name: string) => { if (SHOTS) await page.screenshot({ path: `${SHOTS}/${name}.png` }); };

test("a gym's website closes when it is blocked and opens again when restored", async ({ page, request }) => {
  const admin = await adminAuth(request);
  const me = await request.get(`${API}/auth/me`, { headers: bearer(await apiToken(request, seed().accounts.owner)) });
  const website = `${API}/superadmin/gym-ops/${(await me.json()).workspace_id}/website`;
  const act = async (action: string) => {
    const res = await request.post(website, { ...admin, data: { action, reason: "Copied photos" } });
    expect(res.status(), await res.text()).toBe(200);
    return res.json();
  };
  const closed = page.getByText("Website not found or not published");
  await act("launch");
  await page.goto(`/${seed().alpha}`);
  await expect(page.getByRole("heading", { level: 1 }).first()).toBeVisible();
  await expect(closed).toHaveCount(0);
  await act("block");
  await page.reload();
  await expect(closed).toBeVisible();
  await act("restore");
  await page.reload();
  await expect(page.getByRole("heading", { level: 1 }).first()).toBeVisible();
  await expect(closed).toHaveCount(0);
});

test("a coupon made by the super admin takes money off at checkout", async ({ page, request }) => {
  const made = await request.post(`${API}/superadmin/commerce/coupons`, { ...(await adminAuth(request)), data: { code: "welcome50", percent_off: 50 } });
  expect([200, 201], await made.text()).toContain(made.status());

  await openPay(page, request, seed().accounts.owner);
  await expect(page.getByRole("heading", { name: "Free trial" })).toBeVisible(); // signed in before leaving
  await page.goto("/pay/subscribe");
  const plan = page.getByRole("region", { name: "Your plan" });
  await expect(plan.getByRole("button", { name: "Pay ₹798" })).toBeVisible();
  await plan.getByLabel("Coupon code").fill("nope123");
  await plan.getByRole("button", { name: "Apply" }).click();
  await expect(plan.getByText("This coupon code isn't valid.")).toBeVisible();
  await expect(plan.getByRole("button", { name: "Pay ₹798" })).toBeVisible();
  await plan.getByLabel("Coupon code").fill("welcome50");
  await plan.getByRole("button", { name: "Apply" }).click();
  await expect(plan.getByText("Coupon WELCOME50")).toBeVisible();
  await expect(plan.getByRole("button", { name: "Pay ₹399" })).toBeVisible();
  await shot(page, "pay-coupon");
  await plan.getByRole("button", { name: "Remove" }).click();
  await expect(plan.getByRole("button", { name: "Pay ₹798" })).toBeVisible();
});

test("the public pages give the right contact address", async ({ page }) => {
  for (const path of ["/privacy", "/terms", "/delete-account"]) {
    await page.goto(path);
    await expect(page.getByRole("link", { name: "contact@repsi.app" }).first()).toBeVisible();
    await expect(page.getByText("support@repsi.app")).toHaveCount(0);
    await shot(page, `public${path.replace("/", "-")}`);
  }
});
