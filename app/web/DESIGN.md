# REPSI — DESIGN.md

Format follows the DESIGN.md convention collected in
[VoltAgent/awesome-design-md](https://github.com/VoltAgent/awesome-design-md) (MIT). The content is REPSI's own
system, taken from `app/globals.css` and `components/ui/*`. Tokens in code are the source of truth: if this file
and `globals.css` disagree, `globals.css` wins and this file should be updated.

## Overview

Gym management for owners, front-desk staff, trainers and members. Sportswear-style: black and white, heavy
condensed headlines, square corners, large member photos, and REPSI orange only where it means something. Owners use
it on a laptop at the desk; members and trainers mostly on phones; the entrance tablet is read from a metre away.
Do not use another brand's logo, typeface or marks (no three stripes).

## Colors

### Action and accent
| Role | Light | Dark | Token |
|---|---|---|---|
| Primary (buttons) | `#111111`, white text | `#FFFFFF`, black text | `--primary`, `--primary-foreground` |
| Primary hover | `#3D3D3D` | `#D6D6D6` | `--primary-hover` |
| Accent (active nav bar, focus ring, chart highlight, logo slash) | `#FF5A1F` | `#FF5A1F` | `--accent` |
| Link / accent text | `#B8360A` | `#FF8552` | `--link`, `--primary-dark`, `--brand-text` |
| Selected rows, quiet fills | `#EDEDED` | `#2E2E2E` | `--primary-soft` |

`#FF5A1F` fails contrast as text on white: use `--link`. On always-black bands add `.on-ink` so `--brand-text` turns
bright. Always pair `--primary` with `--primary-foreground`, never `text-white`.

### Surface and text
Neutral greys with no warm tint; values live in `globals.css` (`--background`, `--surface`, `--surface-secondary`,
`--border`, `--border-strong`, `--text`, `--text-secondary`, `--text-disabled`). The sidebar is always dark.

### Semantic
Success, warning, error and info each have a `-soft` background. Status is always text + colour, never colour alone.
Payment labels are **Paid**, **Due ₹X**, **Expired**; amounts are shown to staff and the member, never on the tablet.

## Typography

- Headlines: Barlow Condensed 800 (`--font-display`). `main h1` gets it, upper case, without a class; use
  `.font-display` for other titles and large numbers. On the marketing site h1 and h2 both get it at 700 in sentence
  case, with real photos of Indian gyms (`public/images/gym`, sources in its README) instead of decorative shapes.
- Everything else: IBM Plex Sans. Body 14–15px/400, table and meta 13px, labels 13px/500.
- Numbers in tables, KPIs and money use `tabular-nums`. Money via `formatCurrency` (INR by default).
- The mobile app uses Barlow Condensed 700 (sentence case): heavier weights close up the 0 at phone sizes.

## Layout

- Spacing on a 4px grid; card padding 24px (`p-6`), compact cards 16px.
- App shell: fixed left sidebar on `lg+`, bottom/mobile nav below. Content max width ~1280px on dashboards.
- Page pattern: title + breadcrumb → primary action (right) → filters/search → content → pagination.

## Elevation & Depth

Very low shadows (`--shadow-sm` … `--shadow-lg`, 4% alpha in light). Separate surfaces with borders first,
shadow second. Dialogs use `--shadow-lg` plus an overlay.

## Shapes

Square. Every `--radius*` token is 0; tags and chips are rectangles. Only dots, radio buttons and spinners are round.
Avatars are square photos. Gyms' own public sites sit in `.gym-site`, which keeps rounded corners and their own colours.

## Components

- **Buttons** (`components/ui/button.tsx`): variants default (black, white in dark mode), secondary, outline, ghost, destructive, link;
  sizes sm 40px, default 48px, lg 52px, icon 48/40px. `loading` prop shows a spinner and disables the button.
- **Cards** (`card.tsx`): surface background, 1px border, square.
- **Inputs** (`input.tsx`, `phone-input.tsx`, `country-select.tsx`): labelled, start/end icon slots, inline error.
- **Dialogs** (`dialog.tsx`, Radix): confirm destructive or money-related actions (refund, cancel, suspend, delete).
- **Feedback**: `skeleton.tsx`/`dashboard-skeleton.tsx` for loading, `empty-state.tsx` for empty, toasts for success.
- **Tables**: sticky header, right-aligned numbers, row actions in a dropdown menu; become cards below `md`.
- **Charts**: recharts; neutral gridlines, `--accent` for the highlighted series, semantic colours for status series.

## Do's and Don'ts

Do: reuse `components/ui`; keep one primary action per screen; show empty states that explain the next step;
write labels in plain words ("Record payment", not "Submit").

Don't: hard-code hex or `gray/zinc/slate` utilities on app screens; use gradient text, glassmorphism, giant hero
type or decorative 3D on working screens; copy another brand's look from awesome-design-md; add a second UI kit.

## Responsive Behavior

Breakpoints: Tailwind defaults (`sm` 640, `md` 768, `lg` 1024, `xl` 1280). Check 375, 768, 1024 and 1440px.
Touch targets ≥ 44px on member and trainer screens. No page-level horizontal scroll at 375px.

## Accessibility

WCAG 2.2 AA target. Visible `focus-visible` ring using `--ring`. Icon buttons need `aria-label`. Honour
`prefers-reduced-motion`. Check every screen in light and dark mode.
