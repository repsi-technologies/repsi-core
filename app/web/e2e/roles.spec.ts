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
});
