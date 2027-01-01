import { readFileSync } from "node:fs";
import path from "node:path";

import { expect, test, type APIRequestContext, type Page } from "@playwright/test";

import { API, adminAuth } from "./helpers";

// Posts, messages and notices are written and read in the app (my.repsi.app/admin); they show here.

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
  const admin = await adminAuth(request);
  const photo = await request.post(`${API}/superadmin/blog/images`, {
    ...admin, multipart: { file: { name: "class.webp", mimeType: "image/webp", buffer: readFileSync(PHOTO) } },
  });
  expect([200, 201], await photo.text()).toContain(photo.status());
  const post = {
    title: "Five ways to fill quiet hours",
    summary: "Ideas for the slow part of the day.",
    body: "Start with the hours nobody books.\n\n## Offer a morning plan\n\n<script>window.hacked = 1</script> and [a bad link](javascript:alert(1))",
    cover_url: (await photo.json()).url,
  };
  const made = await request.post(`${API}/superadmin/blog`, { ...admin, data: { ...post, status: "draft" } });
  expect([200, 201], await made.text()).toContain(made.status());
  const { id } = await made.json();
  await expectNotPublic(request); // a draft is not public
  const save = async (status: string) => {
    const res = await request.put(`${API}/superadmin/blog/${id}`, { ...admin, data: { ...post, status } });
    expect(res.status(), await res.text()).toBe(200);
  };

  await save("published");
  await page.goto("/blog");
  await expect(page.getByText(post.summary)).toBeVisible();
  const cover = page.locator("main img").first();
  await expect.poll(() => cover.evaluate((img: HTMLImageElement) => img.naturalWidth)).toBeGreaterThan(0);
  await shot(page, "blog-public");
  await page.getByRole("link", { name: /Five ways to fill quiet hours/ }).first().click();
  await expect(page.getByRole("heading", { level: 1, name: post.title })).toBeVisible();
  await expect(page.getByRole("heading", { name: "Offer a morning plan" })).toBeVisible();
  await expect(page.getByText("<script>window.hacked = 1</script>")).toBeVisible(); // shown as words, never run
  expect(await page.evaluate(() => (window as { hacked?: number }).hacked)).toBeUndefined();
  expect(await page.locator('a[href^="javascript:"]').count()).toBe(0);
  await shot(page, "blog-post");
  expect(await (await request.get("/sitemap.xml")).text()).toContain("/blog/five-ways-to-fill-quiet-hours");

  await save("draft");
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

  const inbox = await (await request.get(`${API}/superadmin/inbox`, await adminAuth(request))).text();
  expect(inbox).toContain("Asha Rao");
  expect(inbox).toContain("I design booking apps for studios.");
});

test("a notice set by the super admin shows on the website until it is closed", async ({ page, request }) => {
  const admin = await adminAuth(request);
  const set = (values: object) => request.put(`${API}/superadmin/system/settings`, { ...admin, data: { values } });
  expect((await set({ announcement_active: true, system_announcement: "Repsi 1.4 is here" })).status()).toBe(200);
  await page.goto("/pricing");
  await expect(page.getByText("Repsi 1.4 is here")).toBeVisible();
  await page.getByRole("button", { name: "Close notice" }).click();
  await page.reload();
  await expect(page.getByRole("heading", { level: 1 })).toBeVisible();
  await expect(page.getByText("Repsi 1.4 is here")).toHaveCount(0);
  await set({ announcement_active: false });
});

test("the home page photo needs no scripts, is asked for first and is kept by the browser", async ({ browser, request }) => {
  const context = await browser.newContext({ javaScriptEnabled: false, viewport: { width: 390, height: 844 } });
  const page = await context.newPage();
  const photos: string[] = [];
  page.on("request", (r) => { if (r.url().includes("hero-floor")) photos.push(r.url()); });
  await page.goto("/");
  await expect(page.getByRole("heading", { level: 1 })).toBeVisible();
  await expect(page.locator('link[rel="preload"][href*="hero-floor"]')).toHaveCount(2);
  // The busiest hour is the full height of the chart, and a blurred copy stands in until the photo arrives.
  const busiest = page.locator(".hero-bar").nth(13);
  await expect.poll(() => busiest.evaluate((e) => getComputedStyle(e).clipPath)).toMatch(/^inset\((0px|4%|calc\(0%|0%)/);
  expect(await busiest.locator(".hero-photo").evaluate((e) => getComputedStyle(e).backgroundImage)).toContain("data:image/webp");
  // A phone downloads the small copy only, once.
  expect(photos.map((u) => u.split("/").pop())).toEqual(["hero-floor-small.avif"]);
  await context.close();

  const photo = await request.get("/images/gym/hero-floor-small.avif");
  expect(photo.headers()["content-type"]).toBe("image/avif");
  expect(photo.headers()["cache-control"]).toContain("max-age=86400");
});
