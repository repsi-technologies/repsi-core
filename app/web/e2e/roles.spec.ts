import { expect, test } from "@playwright/test";
import { API, apiToken, bearer, seed } from "./helpers";

test.describe("roles and tenant isolation", () => {
  test("the API enforces roles and tenancy, not just the UI", async ({ request }) => {
    const s = seed();
    const member = await apiToken(request, s.accounts.member);
    const other = await apiToken(request, s.accounts.other_owner);
    expect((await request.get(`${API}/dashboard/metrics`, { headers: bearer(member) })).status()).toBe(403);
    expect((await request.get(`${API}/reports/revenue`, { headers: bearer(member) })).status()).toBe(403);
    expect((await request.get(`${API}/members/${s.member_id}`, { headers: bearer(other) })).status()).toBe(404);
    expect((await request.get(`${API}/superadmin/overview`, { headers: bearer(other) })).status()).toBe(403);
  });

  test("super admin enters the control center with a one-time code from the app", async ({ page, request }) => {
    const admin = await apiToken(request, seed().accounts.superadmin);
    const made = await request.post(`${API}/auth/handoff`, { headers: bearer(admin) });
    expect(made.status()).toBe(200);
    const { code } = await made.json();
    // The address apps up to 0.3.2 use; the browser carries the fragment across the redirect.
    await page.goto(`/login?redirect=%2Fsuperadmin%2Fusers#handoff=${code}`);
    await expect(page).toHaveURL(/\/superadmin\/users$/);
    await expect(page.getByRole("heading", { name: "Users" }).first()).toBeVisible();
    expect((await request.post(`${API}/auth/handoff/consume`, { data: { code } })).status()).toBe(401);
  });

  test("the control center without a session points to the app", async ({ page }) => {
    await page.goto("/superadmin/users");
    await expect(page).toHaveURL(/\/superadmin\/enter$/);
    await expect(page.getByRole("link", { name: "Open the REPSI app" })).toBeVisible();
  });
});
