import { expect, type APIRequestContext, type Page } from "@playwright/test";
import { readFileSync } from "node:fs";
import path from "node:path";

export interface Account {
  email: string;
  password: string;
  role: string;
  workspace: string | null;
  user_id: string;
}

export interface Seed {
  alpha: string;
  beta: string;
  plan_id: string;
  member_id: string;
  accounts: Record<"owner" | "staff" | "trainer" | "member" | "independent" | "other_owner" | "superadmin", Account>;
}

/** Accounts written by app/api/scripts/e2e_seed.py for this run (random passwords, scratch DB). */
export function seed(): Seed {
  return JSON.parse(readFileSync(path.resolve(__dirname, ".tmp/accounts.json"), "utf-8"));
}

export const API = "/api/v1";

/** Opens checkout the way the app does: signed in with a one-time link. */
export async function openPay(page: Page, request: APIRequestContext, account: Account) {
  const res = await request.post(`${API}/saas-billing/handoff`, { headers: bearer(await apiToken(request, account)) });
  expect(res.status(), await res.text()).toBe(200);
  const link = new URL((await res.json()).url);
  await page.goto(`/pay${link.search}`);
  await expect(page).toHaveURL(/\/pay$/); // token removed from the address bar
}

/** API sign-in through the Next proxy; returns the bearer token. */
export async function apiToken(request: APIRequestContext, account: Account): Promise<string> {
  const res = await request.post(`${API}/auth/login`, { data: { email: account.email, password: account.password } });
  expect(res.status(), await res.text()).toBe(200);
  return (await res.json()).access_token;
}

export function bearer(token: string) {
  return { Authorization: `Bearer ${token}` };
}

/** Opens the control center the way a super admin does: with a one-time code from the app. */
export async function openAdmin(page: Page, request: APIRequestContext) {
  const token = await apiToken(request, seed().accounts.superadmin);
  const res = await request.post(`${API}/auth/handoff`, { headers: bearer(token) });
  expect(res.status(), await res.text()).toBe(200);
  await page.goto(`/login?redirect=%2Fsuperadmin%2Fusers#handoff=${(await res.json()).code}`);
  await expect(page).toHaveURL(/\/superadmin\/users$/);
}
