# Repsi 1.1: flame look, wider wording, three plans

Status: approved by the owner on the design canvas (https://claude.ai/artifact/GCUoPKk7AybgdruMUBDpQV), prices given in chat.

## Why

The teal look did not feel like fitness and did not match the logo. The words only spoke to gyms. Prices were
only in rupees, and extras were sold separately.

## Goals

- One look taken from the logo: flame orange `#FF5A1F`, black `#0A0A0A`, white and greys. Light and dark.
- One strong typeface, Anek, which also covers Tamil, Malayalam and Hindi.
- Photos of South Indian athletes and studios. A strict grid. Works from 320 px wide upwards.
- Words that fit gyms, fitness studios and every other fitness business, anywhere.
- Basic, Growth and Pro in INR, USD, EUR and GBP. Every feature in every plan; only size, setup and support differ.
- Each business sees its own currency.

Not goals: taking money in currencies other than INR (not available yet), changing what a role may do on the server.

It has failed if text is hard to read on orange, a page scrolls sideways on a phone, or a price differs between the
website, the checkout and the server.

## Approaches

| Question | Options | Choice |
|---|---|---|
| Look | (a) change colours only; (b) colours, shared widgets, then the main screens; (c) rewrite | **b**. (a) keeps the layouts the owner disliked, (c) risks working code. |
| Landing hero | (a) headline over a photo; (b) one photo cut into strips whose heights are the check-ins of a day | **b**. It shows what the product does and nobody else has it. |
| Prices | (a) convert from rupees; (b) a set price per currency | **b**. Round prices, and they do not move with exchange rates. |
| Front desk staff | (a) keep the trainer screen; (b) the business home without the owner's tools | **b**. The server already lets staff see members, visits and dues, and refuses trainer calls. |

## Rules

- Text and icons on orange are black, never white.
- Orange marks the main action and the one number that matters. The rest is black, white and grey.
- Prices live in `app/api/app/core/saas_catalog.py`. The website copy must match it.
- Prices for extra branches are drafts until the owner confirms them (`docs/payments/pricing.md`).
