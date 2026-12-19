import { expect, test, type APIRequestContext } from "@playwright/test";
import { readFileSync } from "node:fs";
import path from "node:path";
import { API, apiToken, bearer, loginUi, seed } from "./helpers";

const PHOTO = readFileSync(path.resolve(__dirname, "../public/logos/logo.png"));

/** A member on the seeded ₹1,500 plan who has not paid yet. */
async function unpaidMember(request: APIRequestContext, name: string) {
  const s = seed();
  const owner = await apiToken(request, s.accounts.owner);
  const phone = `98${Date.now().toString().slice(-8)}`;
  const created = await request.post(`${API}/members`, { headers: bearer(owner), data: { first_name: name, last_name: "Test", phone: `+91${phone}` } });
  expect(created.status(), await created.text()).toBe(201);
  const id = (await created.json()).id as string;
  const today = new Date().toLocaleDateString("en-CA", { timeZone: "Asia/Kolkata" });
  const m = await request.post(`${API}/memberships/`, { headers: bearer(owner), data: { member_id: id, plan_id: s.plan_id, start_date: today } });
  expect(m.status(), await m.text()).toBe(201);
  return { s, id, phone, name: `${name} Test` };
}

test.describe("photos, number check-in, events and payments", () => {
  test("owner uploads a member's photo and it shows in the member list", async ({ page, request }) => {
    const m = await unpaidMember(request, `Photo${Date.now() % 10000}`);
    await loginUi(page, m.s.accounts.owner);
    await page.goto(`/${m.s.alpha}/members/${m.id}`);
    await page.getByLabel("Choose a photo").setInputFiles({ name: "me.png", mimeType: "image/png", buffer: PHOTO });
    await expect(page.getByRole("img", { name: `Photo of ${m.name}` })).toBeVisible();
    await page.goto(`/${m.s.alpha}/members`);
    const row = page.getByRole("row").filter({ hasText: m.name });
    await expect(row.locator("img")).toBeVisible();
    await expect(row.getByText(/Due ₹1,500/)).toBeVisible();
  });

  test("a payment recorded at the desk turns Due into Paid", async ({ page, request }) => {
    const m = await unpaidMember(request, `Payer${Date.now() % 10000}`);
    await loginUi(page, m.s.accounts.owner);
    await page.goto(`/${m.s.alpha}/payments`);
    await page.locator("main").getByRole("button", { name: /record|collect/i }).first().click();
    const member = page.locator("#pay-member");
    await expect(member.locator("option", { hasText: m.name })).toHaveCount(1);
    await member.selectOption(m.id);
    await expect(page.locator("#pay-amount")).toHaveValue("1500");
    await page.locator("form").getByRole("button", { name: /record|collect|save|confirm/i }).click();
    await expect(page.locator("#pay-member")).toBeHidden();
    await expect(page.getByText(m.name).first()).toBeVisible();
    await page.goto(`/${m.s.alpha}/members`);
    await expect(page.getByRole("row").filter({ hasText: m.name }).getByText("Paid", { exact: true })).toBeVisible();
  });

  test("a tablet checks a member in by mobile number without showing what they owe", async ({ page, request, browser }) => {
    const m = await unpaidMember(request, `Gate${Date.now() % 10000}`);
    await loginUi(page, m.s.accounts.owner);
    await page.goto(`/${m.s.alpha}/attendance/tablets`);
    await page.getByRole("button", { name: "Add a tablet" }).first().click();
    await page.locator("#tablet-name").fill("Front door");
    const added = page.waitForResponse((r) => r.request().method() === "POST" && /kiosk|tablet/.test(r.url()));
    await page.getByRole("button", { name: "Get the link" }).click();
    const token = (await (await added).json()).token as string;
    expect(token).toBeTruthy();

    // A separate browser with no sign-in, like a real tablet.
    const tablet = await (await browser.newContext()).newPage();
    await tablet.goto(`/kiosk#${token}`);
    await expect(tablet.getByRole("button", { name: "Go" })).toBeVisible();
    for (const d of m.phone) await tablet.keyboard.press(d);
    await tablet.getByRole("button", { name: "Go" }).click();
    await expect(tablet.getByRole("status")).toContainText(m.name.split(" ")[0]);
    await expect(tablet.locator("body")).not.toContainText("₹");
    await tablet.context().close();

    // Attendance history shows the visit and exports it.
    await page.goto(`/${m.s.alpha}/attendance/history`);
    await expect(page.getByText(m.name).first()).toBeVisible();
    await expect(page.getByText("Invalid Date")).toHaveCount(0);
    const download = page.waitForEvent("download");
    await page.getByRole("button", { name: "Export CSV" }).click();
    expect((await download).suggestedFilename()).toMatch(/\.csv$/);
  });

  test("a tablet link that was never issued cannot check anyone in", async ({ page }) => {
    await page.goto("/kiosk#not-a-real-tablet-token");
    await expect(page.getByRole("heading", { name: /tablet isn.t set up/i })).toBeVisible();
  });

  test("owner adds an event and members can see it", async ({ page, request }) => {
    const s = seed();
    const title = `Open day ${Date.now() % 100000}`;
    await loginUi(page, s.accounts.owner);
    await page.goto(`/${s.alpha}/events`);
    await page.getByRole("button", { name: "New event" }).click();
    await page.locator("#event-title").fill(title);
    await page.locator("#event-starts").fill(new Date(Date.now() + 72 * 3600_000).toISOString().slice(0, 16));
    await page.getByRole("button", { name: "Add event" }).click();
    await expect(page.getByText(title)).toBeVisible();

    const member = await apiToken(request, s.accounts.member);
    const list = await request.get(`${API}/events`, { headers: bearer(member) });
    expect(list.status(), await list.text()).toBe(200);
    expect(JSON.stringify(await list.json())).toContain(title);
  });
});
