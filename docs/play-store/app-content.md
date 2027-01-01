# App content answers for Play Console

Read each answer before you submit it. You are the one declaring it to Google. These match what is saved in Play Console since 29 December 2026, except the lines marked **1.2.0**, which have to be added there.

| Section | Answer |
|---|---|
| Privacy policy | https://repsi.app/privacy |
| Ads | **Yes.** The Shop tab shows partner offers marked Sponsored |
| App access (sign-in details) | Some features need sign-in. Add a reviewer login (see below) |
| Target age | 13 to 15, 16 to 17, 18 and over. Not designed for children. AI is only for 18 and over (see below) |
| Government app | No |
| Financial features | None. The app records gym fees. It doesn't lend, invest or move money |
| Health apps | Activity and fitness, nutrition and weight management. Not a medical device |
| Advertising ID | No |

## Reviewer logins
Google's reviewers can't create accounts or receive WhatsApp codes, so give them two logins that use an **email and password**. Type both into
Play Console yourself (App content, Sign-in details) and keep them working: Google uses them for every update.

The app asks for a birth month and year before AI is first used. Open AI Coach once with **each** login and choose an adult one, so reviewers
see AI working. It can't be changed in the app afterwards; `clear_birth_month` in the runbook resets it.

1. **Personal account (no gym).** Sign up in the app for personal fitness with an email you can open (a 6-digit code is sent to it)
   that has never been used in Repsi. It opens activity
   recording, food log, AI coach, health data and Shop. Guidance: "On the sign-in screen choose Just me, tap Email / password, then enter these details. No code and no gym
   are needed. If a bar asks to verify the email, close it with X. Home has every personal feature: Start walk records a walk with location, and
   there are Log food, AI coach, Health data and Shop."
2. **Business owner (demo gym).** See "Sales demo gym" in [`RUNBOOK_OPERATIONS.md`](../RUNBOOK_OPERATIONS.md). Guidance: "On the sign-in screen choose
   My business, tap Email / password, then enter these details. This is a sample gym with made-up members, so messages are not sent, and account, billing and team changes
   are switched off. To try deleting an account, use the personal account."

## Content rating
Contact email: contact@repsi.app. Category: other app type. Result: 3+ / Everyone.

- **Yes:** people can interact or exchange messages (member and trainer), they can report messages, and the app shows online content.
- **No:** everything else, including violence, sexual content, bad language, drugs, gambling, rewards, sharing location with others, a web browser, and
  buying digital goods (the Play build leaves out paying for a plan).

Fill it in again if activities ever become visible to other people, or if the Shop ever sells age-restricted products.

## AI-written answers
Google expects people to be able to report an AI answer inside the app. Every AI answer has a **Report this answer** button. Reports arrive in the
control center (my.repsi.app/admin) under Support, and nobody at the person's gym sees them.

**18 and over only.** The app is for 13 and over, but Google's Gemini API may not be used by, or in apps likely to be used by, people under 18. So:

- The app asks for the birth month and year before the first use of AI, without saying which ages can use it. The answer is saved once.
- The server checks this on every AI request (`app/api/app/services/ai_age.py`), so an old app or a person's own AI key can't get around it.
- Under 18, or not answered yet: nothing is sent to an AI company. The person gets Repsi's built-in suggestions.
- Any sign of being under 18 counts: the birth month, a gym's date of birth or a profile age.

## Data safety
Encrypted in transit: **Yes**. People can ask for deletion: **Yes**, at https://repsi.app/delete-account. Nothing is sold. All 16 types are collected,
none is shared, and none is temporary only.

| Data type | Why | Optional? |
|---|---|---|
| Name | App function, account | No |
| Email address | App function, account, messages from us | Yes |
| User IDs | App function, account | No |
| Phone number | App function, account | Yes |
| Other info (such as age, birth month and height) | App function, personalisation | Yes |
| User payment info (UPI ID or bank details an owner adds) | App function | Yes |
| Purchase history (gym fees) | App function | No |
| Approximate and precise location | App function (recorded activities) | Yes |
| Health info | App function, personalisation | Yes |
| Fitness info | App function, personalisation, advertising (Shop offers use the person's goal) | Yes |
| Other in-app messages (with a trainer) | App function | Yes |
| Photos | App function (profile, meals, payment proof, and since **1.2.0** progress photos) | Yes |
| Files and docs (member documents) | App function | Yes |
| App interactions | Analytics, advertising (offer opens are counted) | No |
| Other user-generated content | App function | Yes |

**Shared: No** holds only while WhatsApp delivery, payment, hosting, map and AI companies act as service providers working for REPSI. That is how Google
defines it. Check the AI providers above all: on Gemini's free plan Google may use what is sent to improve its products, so use a paid key.

## Health Connect declaration
| Permission | Reason to paste |
|---|---|
| Steps | `Shows the person their daily step count, goal progress and streak in REPSI.` |
| Distance | `Shows the person how far they walked each day beside their recorded activities.` |
| Active calories burned | `Shows calories burned each day next to the food the person logs.` |
| Exercise (**1.2.0**) | `Adds runs and workouts recorded on the person's watch to their activity history, and counts them towards the weekly goal they set, only after they turn on Watch workouts. Read-only, optional and off by default. Never used for advertising and never sold.` |
| Total calories burned (**1.2.0**) | `Shows the calories of each watch workout added to the person's activity history. Android needs it to read a workout's calories. Used only after they turn on Watch workouts. Read-only and optional. Never used for advertising and never sold.` |

Use case: fitness and wellness. Read-only, never used for advertising, never sold.

## Foreground service: location
Choose **Background location updates**, then **Other**, and paste:
```
The person taps Start to record a walk, run or ride. The app records the route until they tap Stop, including when the screen is off. A notification shows the whole time. Without the service Android stops the GPS and the route has gaps.
```
Google asks for a short video. On a phone, record: open Activity, tap Start, the notification appears, leave the app with Home, open the notification shade, go back, pause and finish, the map appears. Do not lock the phone: newer Android versions stop a screen recording then.

## Location permission
The form does apply. The app asks only "while using the app" and never asks for background location.
