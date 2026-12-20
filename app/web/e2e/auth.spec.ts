import { expect, test } from "@playwright/test";
import { API, apiToken, bearer, loginUi, seed } from "./helpers";

test.describe("authentication and sessions", () => {
  test("owner signs in and lands on the gym dashboard", async ({ page }) => {
    const s = seed();
    await loginUi(page, s.accounts.owner);
    await expect(page).toHaveURL(new RegExp(`/${s.alpha}/dashboard`));
    await expect(page.getByRole("link", { name: "Reports", exact: true })).toBeVisible();
  });

  test("independent account lands in its personal fitness space", async ({ page }) => {
    const s = seed();
    await loginUi(page, s.accounts.independent);
    await expect(page).toHaveURL(/\/independent$/);
    await expect(page.getByRole("heading", { name: /Welcome back/ })).toBeVisible();
    await expect(page.getByRole("heading", { name: "Today’s workout" })).toBeVisible();
    await expect(page.getByRole("link", { name: "Progress", exact: true })).toBeVisible();
  });

  test("gym members can switch to personal fitness without leaving gym membership", async ({ page }) => {
    const s = seed();
    await loginUi(page, s.accounts.member);
    await page.goto(`/${s.alpha}/member/profile`);
    await page.getByRole("button", { name: "Open personal fitness" }).click();
    await expect(page).toHaveURL(/\/independent$/);
    await expect(page.getByRole("heading", { name: /Welcome back/ })).toBeVisible();
  });

  test("personal dashboard avoids page overflow across screen sizes and themes", async ({ page }) => {
    const s = seed();
    await page.setViewportSize({ width: 375, height: 812 });
    await loginUi(page, s.accounts.independent);

    for (const width of [375, 768, 1024, 1440]) {
      await page.setViewportSize({ width, height: 900 });
      expect(await page.evaluate(() => document.documentElement.scrollWidth <= document.documentElement.clientWidth)).toBe(true);
    }

    await page.evaluate(() => document.documentElement.classList.add("dark"));
    expect(await page.evaluate(() => document.documentElement.scrollWidth <= document.documentElement.clientWidth)).toBe(true);
  });

  test("marketing log in / sign up hand over to the app at my.repsi.app", async ({ page }) => {
    const login = await page.request.get("/login", { maxRedirects: 0 });
    expect(login.status()).toBe(307);
    expect(login.headers()["location"]).toBe("https://my.repsi.app/auth/login");
    // Plan hints survive; arbitrary redirect targets don't.
    const signup = await page.request.get("/signup?plan=growth&next=https://evil.example", { maxRedirects: 0 });
    expect(signup.headers()["location"]).toBe("https://my.repsi.app/auth/signup?plan=growth");
    // Coming from inside the web dashboard keeps the web login.
    const inside = await page.request.get("/login?redirect=%2Fsome-gym%2Fdashboard", { maxRedirects: 0 });
    expect(inside.status()).toBe(200);
  });

  test("signup exposes the independent fitness path", async ({ page }) => {
    await page.goto("/signup?mode=independent&web=1");
    await expect(page.getByRole("radio", { name: /Track my fitness/ })).toBeChecked();
    await expect(page.getByText("Track workouts, food and progress. No gym or payment needed.")).toBeVisible();
  });

  test("wrong password shows an error and stays on login", async ({ page }) => {
    const s = seed();
    await page.goto("/login?web=1");
    await page.getByRole("button", { name: "Mobile number and password" }).click();
    await page.getByLabel("Mobile number or email").fill(s.accounts.owner.email);
    await page.getByLabel("Password", { exact: true }).fill("definitely-wrong");
    await page.getByRole("button", { name: "Sign in", exact: true }).click();
    await expect(page.getByText(/incorrect email, phone or password/i)).toBeVisible();
    await expect(page).toHaveURL(/\/login/);
  });

  test("privacy policy and account deletion open without signing in", async ({ page }) => {
    await page.goto("/delete-account");
    await expect(page.getByRole("heading", { level: 1, name: "Delete your REPSI account" })).toBeVisible();
    await page.goto("/privacy");
    await expect(page.getByRole("heading", { name: "Health Connect data" })).toBeVisible();
    await expect(page).toHaveURL(/\/privacy$/);
  });

  test("protected pages redirect to login without a session", async ({ page }) => {
    const s = seed();
    await page.goto(`/${s.alpha}/members`);
    await expect(page).toHaveURL(/\/login\?redirect=/);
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
