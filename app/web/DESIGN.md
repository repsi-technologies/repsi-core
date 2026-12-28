# REPSI: DESIGN.md

Repsi's look for the website, the app and the company site. The values live in code, and code wins if this file
disagrees: `app/web/app/globals.css` (web), `app/mobile/lib/app/theme/` (app), `app/company/app/globals.css`
(repsitechnologies.in). Structure follows the convention collected in
[VoltAgent/awesome-design-md](https://github.com/VoltAgent/awesome-design-md) (MIT); the content is our own.

## Overview

Software for gyms, fitness studios and every other fitness business, for the people who work and train there, and for
people who train on their own. Made in India, used anywhere. Black, white and grey, with the logo's flame orange for the
one thing that matters on a screen. Strong type, a strict grid, real photos of people training. Professional first:
nothing tilted, overlapping or off the grid.

## Colors

| Role | Light | Dark | Token |
|---|---|---|---|
| Main action (one per screen), marks | `#FF5A1F`, label `#0A0A0A` | same | `--accent`, `--accent-foreground` |
| Buttons, selected states, full-colour panels | `#0A0A0A`, white label | see `globals.css` | `--primary`, `--primary-foreground` |
| Quiet fills | `#F0F0F0` | see `globals.css` | `--surface-secondary` |
| Highlights | `#FFEFE8` | see `globals.css` | `--primary-soft` |
| Links and orange text | `#B83600` | `#FF8F63` | `--link`, `--primary-dark` |
| Page / card | `#F5F5F5` / `#FFFFFF` | `#121212` / see `globals.css` | `--background`, `--surface` |
| Text / quieter text | `#0A0A0A` / `#5C5C5C` | see `globals.css` | `--text`, `--text-secondary` |

- White on orange fails contrast: orange always carries black text. Orange text uses `--link`, never `#FF5A1F`.
- Pair `--primary` with `--primary-foreground`, never `text-white`: it is pale in dark mode.
- The app's side menu is black in both themes.
- Success, warning and error each have a `-soft` background and a `-foreground` text colour. Status is always words plus
  colour. Payment labels are **Paid**, **Due** with the amount, **Expired**; amounts never show on the tablet.
- Don't use Tailwind's purple, blue or emerald. Its neutral classes are mapped to our greys.

## Typography

- Anek, one family across Latin, Tamil, Malayalam and Devanagari, bundled (Open Font License). Headings and large numbers
  are 700 at width 112, everything else 400 to 700 at width 100.
- Sentence case everywhere, buttons and table headings included. No small label above a heading.
- Numbers in tables and money use `tabular-nums`. Money is shown in the currency of the business: `lib/shared/money.dart`
  in the app, `formatCurrency` on the web. Never type ₹ into a screen.

## Words

- Say who it is for: "gyms, fitness studios and every fitness business". A single place is "your business", or "your gym or
  studio" when speaking to a member. Never "tenant" or "workspace".
- "Payments", not "fees". "Leads", not "enquiries". No wording that only makes sense in India, except where a feature is
  only for India (UPI, GST) and says so.
- Text is written for the reader: "Record payment", not "Submit".
- English, Tamil, Malayalam and Hindi change together.

## Layout

- 4px grid. Marketing pages are 1200px wide and left aligned. App screens fill the width with a fixed column grid.
- Dashboards: title, then the main action on the right, then what needs attention, then figures and lists.
- Not everything is a card. Lists use lines, sections use colour bands or space.

## Shapes and depth

Buttons and fields 8px, cards and photos 12px (`--radius*`). Depth comes from colour and lines: only things that float
(menus, dialogs) have a shadow. No gradients or glass effects, except a plain dark fade where text sits on a photo.

## Motion

The landing hero is one photo cut into the hours of a working day; that is the page's one big moment. Elsewhere things
move when they are touched or arrive, to show what changed. `prefers-reduced-motion` turns all of it off.

## Photos

Real people training, mostly from South India, from `public/images/gym` (sources in its README). No generated pictures
and no invented business names on a wall. Product pictures in `public/images/product` are taken from the app with demo data.

## Components

- **Button** (`components/ui/button.tsx`): `accent` (the one orange action), default (black), secondary, outline, ghost,
  destructive, link. `loading` shows a spinner and disables it.
- **Marketing** (`components/marketing/home-hero.tsx`): `CTA`, `CTA_QUIET`, `WRAP`, `H2`; `detail-page.tsx` is the shared
  layout for feature, solution, city and comparison pages.
- **Super admin** (`components/superadmin/kit.tsx`): tables, dialogs and status chips. Dangerous actions ask for a reason.
- **Dialogs** confirm money and destructive actions. **Empty states** say what to do next. **Tables** become cards below `md`.
- **Customers' own sites** sit in `.gym-site`, which keeps each business's colours and the older type. Don't restyle them with ours.

## Claims

Every sentence on a public page must be something the product does today, and planned products say "Coming soon". No
made-up customer counts, ratings or reviews. Prices come from the catalogue, never typed into a page.

## Check before finishing

375, 768, 1280 and 1440px, light and dark, in all four languages, with a keyboard. Touch targets at least 44px, a visible
focus ring, labels on icon buttons, no sideways scroll at 375px. WCAG 2.2 AA.
