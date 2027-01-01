import { expect, test } from "@playwright/test";
import { API, apiToken, bearer, seed } from "./helpers";

test.describe("authentication and sessions", () => {
  test("every former dashboard and sign-in address opens the app", async ({ request }) => {
    const to = async (path: string) => {
      const res = await request.get(path, { maxRedirects: 0 });
      expect(res.status(), path).toBe(307);
      return res.headers()["location"];
    };
    const app = "https://my.repsi.app";
    expect(await to("/login")).toBe(`${app}/auth/login`);
    expect(await to("/login?web=1&redirect=%2Fsome-gym%2Fmembers")).toBe(`${app}/auth/login`);
    // Plan hints survive; arbitrary redirect targets don't.
    expect(await to("/signup?plan=growth&next=https://evil.example")).toBe(`${app}/auth/signup?plan=growth`);
    expect(await to("/signup?mode=independent")).toBe(`${app}/auth/signup?as=individual`);
    expect(await to("/signup?mode=gym")).toBe(`${app}/auth/signup?as=owner`);
    expect(await to("/reset-password?token=abc")).toBe(`${app}/auth/reset-password?token=abc`);
    expect(await to("/invite/accept?token=abc")).toBe(`${app}/invite/accept?token=abc`);
    for (const old of [`/${seed().alpha}/members`, "/independent/nutrition", "/onboarding", "/dashboard"]) {
      expect(await to(old)).toContain(app);
    }
  });

  test("every former control center address opens the same page in the app", async ({ request }) => {
    const to = async (path: string) => {
      const res = await request.get(path, { maxRedirects: 0 });
      expect(res.status(), path).toBe(307);
      return res.headers()["location"];
    };
    const app = "https://my.repsi.app/admin";
    expect(await to("/superadmin")).toBe(`${app}/dashboard`);
    expect(await to("/superadmin/overview")).toBe(`${app}/dashboard`);
    expect(await to("/superadmin/gyms/3f2a-1")).toBe(`${app}/gyms/3f2a-1`);
    expect(await to("/superadmin/users?q=asha")).toBe(`${app}/users?q=asha`);
    // How older versions of the app open it.
    expect(await to("/superadmin/enter?to=%2Fsuperadmin%2Fgyms%2Fapprovals")).toBe(`${app}/gyms/approvals`);
    expect(await to("/login?redirect=%2Fsuperadmin%2Fusers")).toBe(`${app}/users`);
    // Never another site.
    for (const bad of ["https%3A%2F%2Fevil.example%2Fsuperadmin%2Fgyms", "%2Fsuperadmin%2F%2Fevil.example", "%2Fsuperadmin%2F..%2F..%2Fx"]) {
      expect(await to(`/superadmin/enter?to=${bad}`)).toBe(`${app}/dashboard`);
    }
  });

  test("public pages stay on this site", async ({ request }) => {
    for (const path of ["/", "/pricing", "/kiosk", "/pay/subscribe", "/unsubscribe", `/${seed().alpha}`]) {
      expect((await request.get(path, { maxRedirects: 0 })).status(), path).toBe(200);
    }
  });

  test("a tablet checks a member in by mobile number without showing what they owe", async ({ page, request }) => {
    const owner = bearer(await apiToken(request, seed().accounts.owner));
    const phone = `98${Date.now().toString().slice(-8)}`;
    const member = await request.post(`${API}/members`, { headers: owner, data: { first_name: "Gate", last_name: "Test", phone: `+91${phone}` } });
    expect(member.status(), await member.text()).toBe(201);
    const today = new Date().toLocaleDateString("en-CA", { timeZone: "Asia/Kolkata" });
    const m = await request.post(`${API}/memberships/`, { headers: owner, data: { member_id: (await member.json()).id, plan_id: seed().plan_id, start_date: today } });
    expect(m.status(), await m.text()).toBe(201);
    const tablet = await request.post(`${API}/attendance/kiosks`, { headers: owner, data: { name: "Front door" } });
    expect(tablet.status(), await tablet.text()).toBe(201);

    await page.goto(`/kiosk#${(await tablet.json()).token}`);
    await expect(page.getByRole("button", { name: "Go" })).toBeVisible();
    for (const d of phone) await page.keyboard.press(d);
    await page.getByRole("button", { name: "Go" }).click();
    await expect(page.getByRole("status")).toContainText("Gate");
    await expect(page.locator("body")).not.toContainText("₹");
  });

  test("a tablet link that was never issued cannot check anyone in", async ({ page }) => {
    await page.goto("/kiosk#not-a-real-tablet-token");
    await expect(page.getByRole("heading", { name: /tablet isn.t set up/i })).toBeVisible();
  });

  test("privacy policy and account deletion open without signing in", async ({ page }) => {
    await page.goto("/delete-account");
    await expect(page.getByRole("heading", { level: 1, name: "Delete your Repsi account" })).toBeVisible();
    await page.goto("/privacy");
    await expect(page.getByRole("heading", { name: "Health Connect data" })).toBeVisible();
    await expect(page).toHaveURL(/\/privacy$/);
  });

  test("logout revokes the token on the server", async ({ request }) => {
    const s = seed();
    const token = await apiToken(request, s.accounts.staff);
    expect((await request.get(`${API}/auth/me`, { headers: bearer(token) })).status()).toBe(200);
    expect((await request.post(`${API}/auth/logout`, { headers: bearer(token) })).status()).toBe(200);
    expect((await request.get(`${API}/auth/me`, { headers: bearer(token) })).status()).toBe(401);
  });

  test("refresh token rotates and the old one stops working", async ({ request }) => {
    const s = seed();
    const login = await (await request.post(`${API}/auth/login`, {
      data: { email: s.accounts.trainer.email, password: s.accounts.trainer.password },
    })).json();
    const rotated = await request.post(`${API}/auth/refresh`, { data: { refresh_token: login.refresh_token } });
    expect(rotated.status()).toBe(200);
    expect((await request.post(`${API}/auth/refresh`, { data: { refresh_token: login.refresh_token } })).status()).toBe(401);
  });
});

test("a visitor with no account can open a gym's own page", async ({ page, request }) => {
  const owner = bearer(await apiToken(request, seed().accounts.owner));
  const site = await (await request.get(`${API}/websites/my-website`, { headers: owner })).json();
  const published = await request.post(`${API}/websites/my-website/publish`, { headers: owner });
  expect(published.status(), await published.text()).toBe(200);
  await page.goto(`/${site.subdomain ?? site.slug}`);
  await expect(page.getByRole("heading", { level: 1 })).toBeVisible();
  await expect(page.getByText("Open the control center from the app")).toHaveCount(0);
  expect(new URL(page.url()).pathname).toBe(`/${site.subdomain ?? site.slug}`);
});
