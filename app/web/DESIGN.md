# REPSI — DESIGN.md

Repsi's look for the website, the app and the company site. The values live in code, and code wins if this file
disagrees: `app/web/app/globals.css` (web), `app/mobile/lib/app/theme/` (app), `app/company/app/globals.css`
(repsitechnologies.in). Structure follows the convention collected in
[VoltAgent/awesome-design-md](https://github.com/VoltAgent/awesome-design-md) (MIT); the content is our own.

## Overview

Gym management for owners, front-desk staff, trainers and members, and a fitness app for people without a gym. Calm,
friendly and clear: deep teal, white and one orange action. Rounded, with real photos of people training in India. It
must never look like a sportswear brand again: no black surfaces, no condensed capitals, no square corners.

The signature is the **running track**: rounded lanes that fill as something progresses (a plan running out, a step
goal, a product being built). Use it for real progress, never as wallpaper.

## Colors

| Role | Light | Dark | Token |
|---|---|---|---|
| Main action (one per screen) | `#FF6A2B`, label `#0F2B2D` | same | `--accent`, `--accent-foreground` |
| Buttons, selected states, full-colour panels | `#0F4A4C`, white label | `#D9ECE9`, label `#0F2B2D` | `--primary`, `--primary-foreground` |
| Secondary buttons, quiet fills | `#D9ECE9` | `#1F4547` | `--teal-soft` |
| Highlights, selected chips | `#FFE4D6` | `#4A2A1C` | `--primary-soft` |
| Links and orange text | `#B93C0B` | `#FF9A6E` | `--link`, `--primary-dark` |
| Page / card | `#F2F6F5` / `#FFFFFF` | `#0A1F20` / `#113031` | `--background`, `--surface` |
| Text / quieter text | `#0F3336` / `#4A6668` | `#F2F6F5` / `#B4CBC8` | `--text`, `--text-secondary` |

- White on orange fails contrast: orange always carries dark text. Orange text uses `--link`, never `#FF6A2B`.
- Pair `--primary` with `--primary-foreground`, never `text-white`: it is pale in dark mode.
- Dark mode is dark teal, never black.
- Success, warning, error and info each have a `-soft` background and a `-foreground` text colour. Status is always
  words plus colour. Payment labels are **Paid**, **Due ₹X**, **Expired**; amounts never show on the tablet.
- Tailwind's neutral classes (`zinc`, `gray`, `slate`) are mapped to our greens. Don't use its purple, blue or emerald.

## Typography

- Gabarito 700 for headings and large numbers, Figtree 400 to 700 for everything else. Both are bundled (Open Font
  License). Tamil, Malayalam and Hindi fall back to Noto Sans.
- Sentence case everywhere, buttons and table headings included. No capitals for labels and no small label above a heading.
- Numbers in tables, KPIs and money use `tabular-nums`. Money goes through `formatCurrency` (INR by default).
- Text is written for the reader: "Record payment", not "Submit"; "gym", not "tenant" or "workspace".

## Layout

- 4px grid. Cards 24px inside, compact cards 16px. Marketing pages are 1200px wide, left aligned.
- Dashboards: title, then the main action on the right, then filters, content and pages.
- Not everything is a card. Lists use lines, sections use colour bands or space.

## Shapes and depth

Buttons and chips are pills. Tiles 14px, cards 24px, sheets 32px (`--radius*`). Depth comes from colour: only things
that float (menus, dialogs) have a shadow. Don't use gradients or glass effects.

## Motion

One moving moment per screen, about a second long, on load: a lane filling or a number counting. Otherwise things move
only when touched, to show what changed. `prefers-reduced-motion` turns all of it off. Sections don't fade in on scroll.

## Photos

Real people training, from `public/images/gym` (sources in its README). No generated pictures and no invented gym names
on a wall. Product pictures in `public/images/product` are taken from the app with demo data.

## Components

- **Button** (`components/ui/button.tsx`): `accent` (the one orange action), default (teal), secondary, outline, ghost,
  destructive, link. `loading` shows a spinner and disables it.
- **Marketing** (`components/marketing/home-hero.tsx`): `CTA`, `CTA_QUIET`, `WRAP`, `H2`; `detail-page.tsx` is the shared
  layout for feature, solution, city and comparison pages.
- **Super admin** (`components/superadmin/kit.tsx`): tables, dialogs and status chips. Dangerous actions ask for a reason.
- **Dialogs** confirm money and destructive actions. **Empty states** say what to do next. **Tables** become cards below `md`.
- **Gym owners' own sites** sit in `.gym-site`, which keeps each gym's colours and the older type. Don't restyle them with ours.

## Claims

Every sentence on a public page must be something the product does today, and planned products say "Coming soon". No
made-up customer counts, ratings or reviews. Prices come from the API, never typed into a page.

## Check before finishing

375, 768, 1280 and 1440px, light and dark, with a keyboard. Touch targets at least 44px, a visible focus ring, labels on
icon buttons, no sideways scroll at 375px. WCAG 2.2 AA.
