import path from "path";

import { expect, test, type APIRequestContext, type Page } from "@playwright/test";

import { API, apiToken, bearer, openAdmin, seed } from "./helpers";

const SHOTS = process.env.E2E_SHOTS;
const shot = async (page: Page, name: string) => { if (SHOTS) await page.screenshot({ path: `${SHOTS}/${name}.png` }); };
const PHOTO = path.join(__dirname, "../public/images/gym/studio-class.webp");

/** The status can be 200 (Next has already begun sending the page), so check what people and Google get. */
async function expectNotPublic(request: APIRequestContext) {
  const html = await (await request.get("/blog/five-ways-to-fill-quiet-hours")).text();
  expect(html).toContain("Post not found");
  expect(html).toContain('content="noindex"');
  expect(html).not.toContain("the hours nobody books");
}

test("a post written in super admin shows on the blog, and leaves it when taken down", async ({ page, request }) => {
  await openAdmin(page, request);
  await page.goto("/superadmin/blog");
  await page.getByRole("link", { name: "Write a post" }).first().click();

  await page.getByLabel("Title", { exact: true }).fill("Five ways to fill quiet hours");
  const body = page.getByLabel("Post", { exact: true });
  await body.fill("Start with the hours nobody books.\n\n");
  await body.press("Control+End");
  await page.getByRole("button", { name: "Heading" }).click();
  await page.keyboard.type("Offer a morning plan");
  await body.press("Control+End");
  await page.keyboard.type("\n\n<script>window.hacked = 1</script> and [a bad link](javascript:alert(1))");
  await page.getByLabel("Summary").fill("Ideas for the slow part of the day.");
  await page.getByLabel("Choose a picture").last().setInputFiles(PHOTO);
  await expect(page.getByRole("button", { name: "Remove" })).toBeVisible();

  await page.getByRole("button", { name: "Preview" }).click();
  await expect(page.getByRole("heading", { name: "Offer a morning plan" })).toBeVisible();
  await shot(page, "blog-editor");

  // A draft is not public.
  await page.getByRole("button", { name: "Save draft" }).click();
  await expect(page.getByText("Saved", { exact: true })).toBeVisible();
  await expectNotPublic(request);

  await page.getByRole("button", { name: "Publish", exact: true }).click();
  await expect(page.getByText("Live", { exact: true })).toBeVisible();
  await shot(page, "blog-published");

  await page.goto("/blog");
  await expect(page.getByText("Ideas for the slow part of the day.")).toBeVisible();
  const cover = page.locator("main img").first();
  await expect.poll(() => cover.evaluate((img: HTMLImageElement) => img.naturalWidth)).toBeGreaterThan(0);
  await shot(page, "blog-public");
  await page.getByRole("link", { name: /Five ways to fill quiet hours/ }).first().click();
  await expect(page.getByRole("heading", { level: 1, name: "Five ways to fill quiet hours" })).toBeVisible();
  await expect(page.getByRole("heading", { name: "Offer a morning plan" })).toBeVisible();
  await expect(page.getByText("<script>window.hacked = 1</script>")).toBeVisible(); // shown as words, never run
  expect(await page.evaluate(() => (window as { hacked?: number }).hacked)).toBeUndefined();
  expect(await page.locator('a[href^="javascript:"]').count()).toBe(0);
  await shot(page, "blog-post");
  expect(await (await request.get("/sitemap.xml")).text()).toContain("/blog/five-ways-to-fill-quiet-hours");

  await page.goto("/superadmin/blog");
  await page.getByRole("link", { name: "Five ways to fill quiet hours" }).click();
  await page.getByRole("button", { name: "Take down" }).click();
  await page.getByRole("dialog").getByRole("button", { name: "Take down" }).click();
  await expect(page.getByText("Draft", { exact: true })).toBeVisible();
  await expectNotPublic(request);
});

test("partner and job forms on the website reach the super admin inbox", async ({ page, request }) => {
  await page.goto("/careers");
  await page.getByLabel("Name").fill("Asha Rao");
  await page.getByLabel("Email").fill("asha@example.com");
  await page.getByLabel("What you do").fill("Design");
  await page.getByLabel("About you").fill("I design booking apps for studios.");
  await page.getByRole("button", { name: "Send" }).click();
  await expect(page.getByText("We have your message")).toBeVisible();
  await page.goto("/careers/old-job");
  await expect(page).toHaveURL(/\/careers$/);
  await page.goto("/partners/portal");
  await expect(page).toHaveURL(/\/partners$/);

  await openAdmin(page, request);
  await page.goto("/superadmin/inbox");
  await page.getByRole("button", { name: "Asha Rao" }).click();
  await expect(page.getByText("I design booking apps for studios.")).toBeVisible();
  await shot(page, "website-inbox");
  await page.getByRole("button", { name: "Mark contacted" }).click();
  await page.getByRole("tab", { name: /Contacted/ }).or(page.getByRole("button", { name: /^Contacted/ })).click();
  await expect(page.getByRole("button", { name: "Asha Rao" })).toBeVisible();
});

test("home, gyms to call, quick jump and the website notice", async ({ page, request }) => {
  const sent = await request.post(`${API}/site/messages`, { data: { kind: "partner", name: "Ravi Kumar", email: "ravi@example.com", subject: "Gym equipment dealer" } });
  expect(sent.ok()).toBe(true);
  await openAdmin(page, request);
  await page.goto("/superadmin/overview");
  await expect(page.getByRole("heading", { name: "Needs you" })).toBeVisible();
  await expect(page.getByText("Loading")).toHaveCount(0);
  await expect(page.getByText("New messages from the website")).toBeVisible();
  await expect(page.getByText(/Ravi Kumar/)).toBeVisible();
  await page.waitForLoadState("networkidle");
  await shot(page, "admin-home");
  await page.goto("/superadmin/gyms-to-call");
  await expect(page.getByRole("heading", { name: "Gyms to call" })).toBeVisible();

  await page.keyboard.press("Control+k");
  await page.getByLabel("Search", { exact: true }).fill("write");
  await shot(page, "admin-jump");
  await page.keyboard.press("Enter");
  await expect(page).toHaveURL(/\/superadmin\/blog\/new$/);

  const admin = bearer(await apiToken(request, seed().accounts.superadmin));
  const set = (values: object) => request.put(`${API}/superadmin/system/settings`, { headers: admin, data: { values } });
  expect((await set({ announcement_active: true, system_announcement: "Repsi 1.4 is here" })).status()).toBe(200);
  await page.goto("/pricing");
  await expect(page.getByText("Repsi 1.4 is here")).toBeVisible();
  await page.getByRole("button", { name: "Close notice" }).click();
  await page.reload();
  await expect(page.getByRole("heading", { level: 1 })).toBeVisible();
  await expect(page.getByText("Repsi 1.4 is here")).toHaveCount(0);
  await set({ announcement_active: false });
});
