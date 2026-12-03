import { expect, test } from "@playwright/test";
import { loginUi, seed } from "./helpers";

test.describe("independent fitness mode", () => {
  test("login and signup highlight free personal fitness and email-only OTP", async ({ page }) => {
    await page.goto("/login?web=1");
    const freeLink = page.getByRole("link", { name: "Start free personal fitness" });
    await expect(freeLink).toBeVisible();
    await expect(freeLink).toHaveAttribute("href", "/signup?mode=independent");

    await page.goto("/signup?mode=independent&web=1");
    await expect(page.getByRole("radio", { name: /Independent fitness/ })).toBeChecked();

    await page.getByLabel("Full name").fill("Kaviya Rajan");
    await page.getByLabel("Email address").fill(`kaviya.${Date.now()}@example.com`);
    await page.getByLabel("Password", { exact: true }).fill("RepsiSolo123!");
    await page.getByLabel("Confirm password").fill("RepsiSolo123!");
    await page.getByRole("button", { name: "Continue", exact: true }).click();

    await expect(page.getByText("Email verification")).toBeVisible();
    await expect(page.getByRole("button", { name: "Send code" })).toBeVisible();
  });

  test("a phone entered at independent signup is verified on WhatsApp, not stored unverified", async ({ page }) => {
    await page.goto("/signup?mode=independent&web=1");
    await page.getByLabel("Full name").fill("Kaviya Rajan");
    await page.getByLabel("Email address").fill(`kaviya.phone.${Date.now()}@example.com`);
    await page.locator("#signup-phone").fill("9876543210");
    await page.getByLabel("Password", { exact: true }).fill("RepsiSolo123!");
    await page.getByLabel("Confirm password").fill("RepsiSolo123!");
    await page.getByRole("button", { name: "Continue", exact: true }).click();

    await expect(
      page.getByText("Send a 6-digit verification code to your email to finish creating your account.")
    ).toHaveCount(0);
    await expect(page.getByText(/whatsapp/i).first()).toBeVisible();
  });

  test("shop lists sponsored partner offers with a disclosure", async ({ page }) => {
    const s = seed();
    await loginUi(page, s.accounts.independent);
    await page.goto("/independent/shop");
    await expect(page.getByRole("heading", { name: "Shop" })).toBeVisible();
    await expect(page.getByText(/REPSI never takes your payment/)).toBeVisible();
    await expect(page.getByText(/No partner offers here yet|Sponsored/).first()).toBeVisible();
    await page.setViewportSize({ width: 375, height: 812 });
    const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
    expect(overflow).toBeLessThanOrEqual(1);
  });

  test("independent onboarding updates profile and returns to dashboard", async ({ page }) => {
    const s = seed();
    await loginUi(page, s.accounts.independent);

    await page.goto("/independent/onboarding");
    await expect(page.getByLabel("Daily step goal")).toBeVisible();
    await page.getByLabel("Daily step goal").fill("9000");
    await page.getByRole("button", { name: /Save (profile|and go to dashboard)/ }).click();

    await expect(page).toHaveURL(/\/independent$/);
    await expect(page.getByRole("link", { name: /Start Walk \/ Run/ })).toBeVisible();
  });

  test("nutrition logs South Indian food, hydration, and calculates calorie targets", async ({ page }) => {
    const s = seed();
    await loginUi(page, s.accounts.independent);

    await page.goto("/independent/nutrition");
    await expect(page.getByRole("heading", { name: "Nutrition & Calories" })).toBeVisible();

    await page.getByPlaceholder(/Search Idli/).fill("Idli");
    const firstAdd = page.getByRole("button", { name: "Add", exact: true }).first();
    await expect(firstAdd).toBeVisible();
    await firstAdd.click();
    await expect(page.getByText(/Added .* to breakfast/i)).toBeVisible();

    await page.getByRole("button", { name: "+250ml" }).click();
    await expect(page.getByText(/250\s*\//)).toBeVisible();

    await page.getByRole("button", { name: "Calculate", exact: true }).click();
    await expect(page.getByText(/Target:\s*\d+\s*kcal\/day/i)).toBeVisible();

    await page.setViewportSize({ width: 375, height: 812 });
    const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
    expect(overflow).toBeLessThanOrEqual(1);
  });

  test("activity page tracks browser GPS controls, manual steps, and fits mobile viewport", async ({ page, context }) => {
    await context.grantPermissions(["geolocation"]);
    await context.setGeolocation({ latitude: 13.0827, longitude: 80.2707 });

    const s = seed();
    await loginUi(page, s.accounts.independent);

    await page.goto("/independent/activity");
    await expect(page.getByRole("heading", { name: "Activity, GPS & Steps" })).toBeVisible();

    await page.getByRole("button", { name: /Start walking/i }).click();
    await expect(page.getByRole("button", { name: /Pause/i })).toBeVisible();
    await expect(page.getByRole("button", { name: /Finish & Save/i })).toBeVisible();
    await page.getByRole("button", { name: /Finish & Save/i }).click();

    await page.getByPlaceholder("Update today's steps manually…").fill("6400");
    await page.getByRole("button", { name: "Save", exact: true }).click();
    await expect(page.getByText(/6,400|6400/)).toBeVisible();

    await page.setViewportSize({ width: 375, height: 812 });
    const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
    expect(overflow).toBeLessThanOrEqual(1);
  });
});
