# Instagram and Facebook ad leads

Leads from a gym's Instagram and Facebook lead ads go into its REPSI CRM. There are two ways in:

| Way | Needs | Who can use it |
| --- | --- | --- |
| Upload the leads file (CSV) from Meta | Nothing. Works today. | Anyone who works the CRM |
| Connect the gym's Facebook Page, leads arrive by themselves | REPSI's own Meta app, approved by Meta (below) | Gym owner or admin |

In the app: **CRM > Instagram**.

Instagram lead ads always belong to a Facebook Page. The gym's Instagram account must be linked to that Page, and the
person connecting must be an admin of it.

## Set up the Meta app (once, for all of REPSI)

1. On <https://developers.facebook.com/apps>, create an app of type **Business**.
2. Add **Facebook Login**. Under its settings, add this redirect address:
   `https://api.repsi.app/api/v1/integrations/meta/callback`
3. Make up a long random word for the webhook check (the *verify token*).
4. On the server, add these to `/etc/repsi/production.env` and restart the API and the worker. Set all three or none;
   `check_production_env.py` refuses a half-filled set.

   ```
   META_APP_ID=
   META_APP_SECRET=
   META_WEBHOOK_VERIFY_TOKEN=
   ```

5. Back in the Meta app, add **Webhooks**, choose the object **Page**, enter
   `https://api.repsi.app/api/v1/integrations/meta/webhook` and the verify token, then subscribe to **leadgen**.
6. Test with a Page owned by someone who has a role in the Meta app. Meta's Lead Ads Testing Tool sends a test lead.
7. For other gyms' Pages, finish **Business Verification** and request Advanced Access through **App Review** for:
   `pages_show_list`, `pages_read_engagement`, `pages_manage_metadata`, `pages_manage_ads`, `leads_retrieval`,
   `ads_management`.

Until step 7 is approved, Meta only lets people with a role in the app connect. Other gyms can use the CSV upload.
While the three values are empty the app hides the connect button and says so.

## How it works

- `POST /crm/instagram/connect` returns Meta's sign-in address. After sign-in the owner sees the gym's name, picks the
  Pages and confirms. The Page's token is stored encrypted and never reaches the app.
- Meta calls the webhook for each lead. REPSI checks the signature, records the lead id and answers at once. The
  `meta_leads` job (every minute) fetches the details and adds the lead, retrying if Meta is down.
- The same lead id is added only once, whether it arrives by webhook, by **Get leads now** or in a file.
- **Get leads now** looks back 90 days, which is how long Meta keeps leads.
- If Meta ends a connection (password changed, admin removed), the Page shows **Connect again**.
- Disconnecting removes the token. Leads already in the CRM stay.

Code: `app/api/app/services/meta_leads.py`, `app/api/app/api/v1/meta_leads.py`, `app/api/app/models/meta_leads.py`,
`app/mobile/lib/features/owner_tools/crm/instagram_leads_view.dart`. Tests: `app/api/tests/test_meta_leads.py`,
`app/mobile/test/owner_single_dashboard_test.dart`.
