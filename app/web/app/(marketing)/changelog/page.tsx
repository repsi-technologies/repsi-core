import { MarketingNav } from "@/components/marketing/marketing-nav";
import { MarketingFooter } from "@/components/marketing/marketing-footer";
import { FadeIn } from "@/components/ui/fade-in";

type Release = { version: string; date: string; title: string; items: string[] };

// Newest first. Keep in step with README.md, app/api/app/api/v1/app_release.py and the app's whatsNew.
const RELEASES: Release[] = [
  {
    version: "1.3.1",
    date: "1 Jan 2027",
    title: "Share every activity",
    items: [
      "Share or save a picture of any walk, workout or day of steps, not only runs.",
      "Tap a past activity in Progress to open it.",
      "The shop shows every product, and only the categories that have some.",
      "Gyms: switching staff or trainers back on now works, within your plan's limits.",
      "The password box can always be edited, also after you show the password and go back to your email.",
      "Shop pictures now show in the browser too, and show the whole product.",
    ],
  },
  {
    version: "1.3.0",
    date: "1 Jan 2027",
    title: "Easier to start",
    items: [
      "Start workout now starts one. Train at the gym or at home, with five home workouts that need no equipment.",
      "Before a run, choose how far you want to go, the kind of run and your shoes, or just start. Repsi adds up the distance on each pair.",
      "See your run in large numbers on the full screen: distance, time, pace and the pace of your last km.",
      "Save a picture of your run to your phone, or share it, straight after you finish.",
      "The food page is simpler. Tap any food to change the amount or the meal. Recent foods are under Add and ask how much first.",
      "Plainer words on every member screen.",
    ],
  },
  {
    version: "1.2.0",
    date: "31 Dec 2026",
    title: "For runners and people working towards a goal",
    items: [
      "Six-pack goal: a weekly run and lifting plan, your weight and waist, and progress photos only you can see. For people aged 18 and over.",
      "Runs show the pace of every km, your fastest and slowest, and how you did last time on the same route.",
      "Share a run to Instagram as a see-through sticker, a pace card or a route card. The start and finish are left out.",
      "Food has real photos and easy portions, such as 2 idlis or half a plate. Scan a barcode, or type only the calories.",
      "Bring your history from Strava and MyFitnessPal, and let workouts from your watch add themselves.",
      "Fixed: on my.repsi.app, the shape of a route was drawn wrong.",
    ],
  },
  {
    version: "1.1.3",
    date: "29 Dec 2026",
    title: "Unlimited members on Growth, and clearer payments",
    items: [
      "Growth now covers any number of members, with 10 trainers and 10 staff per branch.",
      "Setup is free on Growth and Pro: we set up your account and bring in your member list. On Basic it costs ₹499, once, with the first payment.",
      "Billing opens in its own browser tab, so your place in Repsi stays open.",
      "A business without an active plan can see and choose one from its home screen.",
      "If a payment page can't open, Repsi says so clearly and nothing is charged.",
      "Fixed: when the Repsi team gave a business more trial days, the account could stay locked.",
    ],
  },
  {
    version: "1.1.2",
    date: "29 Dec 2026",
    title: "AI is for people aged 18 and over",
    items: [
      "Repsi asks for your birth month and year once, before you first use AI. Only the month and year are saved, and they are never sent to an AI company.",
      "For anyone under 18, nothing is sent to an AI company. They get Repsi's own workout, meal and coach suggestions.",
      "The privacy policy explains who AI is for and what is sent.",
    ],
  },
  {
    version: "1.1.1",
    date: "29 Dec 2026",
    title: "Report an AI answer, and a clearer privacy policy",
    items: [
      "Every AI answer has a \"Report this answer\" button. Reports go to the Repsi team, not to the gym.",
      "Walks, runs and workouts are private to the person who recorded them. The \"Who can see this\" choice did nothing, so it is gone.",
      "The privacy policy covers documents, trainer messages, payment details owners add and Shop offers.",
      "Meal plans from the AI Coach show their real calories and protein, and the button that follows a plan now saves it.",
      "You can write to us at contact@repsi.app.",
    ],
  },
  {
    version: "1.1.0",
    date: "29 Dec 2026",
    title: "Flame orange, three plans and your own currency",
    items: [
      "A new look in flame orange and black, in light and dark, on a phone, a tablet and a computer.",
      "The owner's home shows who is in now, what you collected this month, who still owes and whose plan is ending, with a button for each.",
      "Front desk staff have their own home with members, check-ins and their shift. Before, the app sent them to a trainer screen that did not load.",
      "Each business sees its own currency on every screen, receipt and report.",
      "Three plans, Basic, Growth and Pro, with prices in rupees, dollars, euros and pounds. Every feature is in every plan.",
      "Clearer words for gyms, fitness studios and every other fitness business, in English, Tamil, Malayalam and Hindi.",
      "A new home page on repsi.app.",
      "Fixed: members who had already renewed were still listed under plans ending.",
    ],
  },
  {
    version: "1.0.0",
    date: "25 Dec 2026",
    title: "A new look, and Repsi for personal trainers",
    items: [
      "A new look on every screen, in light and dark, with photos and calmer colours.",
      "Personal trainers can use Repsi without a gym: clients, workout and diet plans, a calendar, video calls, payments and reminders.",
      "Running, walking, steps, food and progress are clearer and easier to use.",
      "Gym owners can use a coupon code when they pay for Repsi.",
      "Anyone can open a gym's public page again without signing in.",
      "The repsi.app website is redesigned.",
      "Fixed: approving or rejecting a member's payment proof could fail, and a broadcast with one failed message could lose its results.",
    ],
  },
  {
    version: "0.5.0",
    date: "20 Dec 2026",
    title: "Faster screens, a clearer menu and simpler checkout",
    items: [
      "Screens you have already opened come back at once, without a loading screen.",
      "The menu on a computer is grouped: Members, Money, Training, Grow, Team and Gym.",
      "Sign-in is simpler: Google, Mobile OTP or Email / password, with a side for gym owners and a side for personal use.",
      "Dashboards have photos and friendlier empty screens.",
      "Form messages now sit under the box they belong to.",
      "The plan and checkout pages list each extra on one line with a small icon, its price and one button.",
      "The repsi.app home page has a new look with motion.",
    ],
  },
  {
    version: "0.4.0",
    date: "20 Dec 2026",
    title: "One REPSI app for everything",
    items: [
      "The dashboard and sign-in on repsi.app are gone. Everything is in the REPSI app: on your phone, on your computer, or in any browser at my.repsi.app. Old links and email links open there.",
      "Members can book classes, join the waiting list and read documents their gym shares.",
      "Owners: renewals due with WhatsApp reminders, check-in rules, staff roles, machines, importing members from a file, and approving several payments at once.",
      "Trainers: client notes, planned sessions, programs and diet plans.",
      "Workout programs can be built in the app, and leads from Instagram ads can be added to your CRM from a file.",
    ],
  },
  {
    version: "0.3.2",
    date: "20 Dec 2026",
    title: "Three clear ways to sign in, updates from Google Play and a new home page",
    items: [
      "Sign in with Google, with a code to your mobile number, or with your mobile number and password. All three are on the first screen.",
      "On Android, the app checks Google Play for updates.",
      "The repsi.app home page is redesigned with photos from Indian gyms and studios.",
    ],
  },
  {
    version: "0.3.1",
    date: "20 Dec 2026",
    title: "Simpler sign-in, adding people by mobile number, and pick-your-own pricing",
    items: [
      "Sign-in and sign-up put Google first, then your mobile number, then email and password. Signing up with a mobile number needs only your name, and signing up with email needs only one emailed code.",
      "Adding a member or trainer starts with one question: do they have a REPSI ID? If yes, enter it and they accept the invitation. If not, add their name and mobile number, and they can sign in with that number. There is no password to share.",
      "Pick-your-own pricing: a Basic plan, plus only the extras your gym wants, such as CRM, a website, more members or another branch. Gyms already on a package keep it. Online payment isn't open yet, so nothing changes for your gym today.",
      "A new repsi.app home page that shows the real product, with the same light look for everyone.",
      "Attendance follows your gym's own clock: today's check-ins, the busiest time, streaks and analytics now count early morning visits on the right day.",
      "Privacy policy and account deletion are in Settings in the app for everyone, and on repsi.app.",
      "Fixes: trainers and converted leads no longer get a shared starting password, converting a lead never changes an existing person's password, the renewals list opens when a member has no email and shows each member once, and CRM lead cards fit their column.",
    ],
  },
  {
    version: "0.3.0",
    date: "20 Dec 2026",
    title: "Member photos, mobile number check-in, events and a new look",
    items: [
      "Every member can have a photo, taken with the camera or uploaded by the gym or the member. It shows in the member list, profile, payments and attendance, with a Paid, Due or Expired label beside the name.",
      "Check in by mobile number: put a tablet at the entrance, and members type their number to see their photo and Checked in. If something needs attention it asks them to see the front desk. Amounts owed are only ever shown to staff.",
      "Events: share gym events with your members. The dashboard also shows today's birthdays, so you can send a wish in the app.",
      "Member counts on the dashboard: men, women, seniors, personal training, and members on each plan.",
      "A new black and white look across the web dashboard, the website and the phone app, with a redrawn icon.",
      "Fixes: payments recorded at the desk now count towards the membership, so paid members no longer show as due. The payments page shows only real figures. Web attendance times are correct for your time zone, attendance history and its export work again, every member can be chosen when recording a payment, and reports and step counts are right just after midnight.",
    ],
  },
  {
    version: "0.2.9",
    date: "9 Dec 2026",
    title: "A much better Nutrition tab: photo scans, recipes, BMI and smarter tips",
    items: [
      "Scan your plate with the back or front camera, or upload a food photo. You see the photo and every dish we found, can swap a dish for a better match or search for it, adjust grams and pick the meal before anything is added.",
      "Every dish now has a picture, and you can add your own photo to custom foods and recipes. Log single pieces too: one idli, one idiyappam, one puri, one gulab jamun, one momo and more.",
      "A Search tab on the Nutrition page with categories and a high-protein filter, so you can find and add any dish quickly.",
      "Meals & Recipes (top right of Nutrition): save meals you eat often, home recipes split into servings, and whole-day plans, then log any of them in one tap.",
      "The calorie and macro calculator now shows your BMI on an animated speedometer with your healthy weight range.",
      "An animated calorie ring and colour-coded protein, carbs and fat meters, plus tips that tell you when protein is low (with foods to add), when you are over your calories, or when to drink water. Your walks and calories burned show on the same page.",
    ],
  },
  {
    version: "0.2.8",
    date: "8 Dec 2026",
    title: "Section fees, smarter payment proofs and member receipts",
    items: [
      "Member sections can have their own monthly fee. Set it while setting up the gym, in the app's sections screen or under Settings, Member Sections & Fees on the web. Approving a member in that section fills in the fee for the plan's length automatically.",
      "The dues list, fee reminders and the member CSV export can be narrowed to one section, so you can remind only hostellers or export only the morning batch.",
      "Payment screenshots are read when the member attaches them: the UTR is filled in for them, and the gym sees a warning when the amount, UTR or status does not match. Warnings never block an approval.",
      "Members can download a PDF receipt for every paid fee from the payments page.",
      "Super admins open the web control center from the app already signed in, with a one-time link that expires in two minutes.",
      "Fixes: the sign-in code boxes are announced to screen readers, the dashboard shows fees owed while it loads, and only one sidebar item is highlighted at a time.",
    ],
  },
  {
    version: "0.2.7",
    date: "8 Dec 2026",
    title: "One app for members, sections and trainers in gym setup, and a home screen widget",
    items: [
      "One app for everyone: members keep the same personal home and tabs (Activity, Workouts, Nutrition). Joining a gym adds its pass, fees, trainer, trainer's plan and diet plan to that home instead of switching to a second mode.",
      "Gym setup now has a Member sections step with quick picks (morning batch, women only, staff family and more), and you can invite trainers by REP ID or QR while setting up. Approving a join request can create a new section on the spot.",
      "The owner dashboard shows how much members owe and how much is overdue, with one tap to the dues list.",
      "Fee reminders: send yourself a test to see exactly what members get and whether WhatsApp is ready, and see why any member was not reached (no app account, no phone, WhatsApp not opted in). Gyms can manage sections from the web dashboard too.",
      "Android: a home screen widget with today's steps, streak, water and planned workout, and REPSI alerts in the phone's notification shade while the app runs in the background.",
      "Fixes: members are asked for their fitness goal once per account, not once per device, the sidebar highlights the page that is open, and the approve buttons stay visible on short screens.",
    ],
  },
  {
    version: "0.2.6",
    date: "8 Dec 2026",
    title: "Member sections, fee payments members can follow, and the control center back",
    items: [
      "Member sections: create your own groups, such as day scholars by age, hostellers or morning batches, choose one when approving a join request, and filter members by section.",
      "Members now see the fee they owe on their home screen and payments page. They attach the payment screenshot, and the status moves from Under review to paid once the gym approves it.",
      "When a gym rejects a payment proof, the member is told why and can send it again. The payment reference code matches on both sides.",
      "Members can turn WhatsApp fee reminders on or off from the payments page, and the gym sees how many members were already reminded today.",
      "Super admin: the control center opens again from the app. If this browser isn't signed in as a super admin, it asks you to sign in and brings you back, and an expired session renews itself.",
      "Fixes: refreshing a page keeps you on it, dialog titles are readable in dark mode, loading cards no longer flash white, and notifications open the right screen.",
    ],
  },
  {
    version: "0.2.5",
    date: "8 Dec 2026",
    title: "A complete gym setup, verified from the start",
    items: [
      "Gym setup now verifies the owner's mobile number with a WhatsApp code (and the email with an email code) before the gym is created. The business phone is that verified number.",
      "Add every membership plan you sell during setup, say how many trainers you need (or none), and pick the features you want.",
      "Add how members pay you during setup: UPI ID, UPI number, payment QR code and bank details.",
      "Web app: lists no longer come up empty with “Authentication token required” right after signing in, and my.repsi.app opens straight on the sign-in page.",
      "The sign-in page keeps its dark brand panel in light mode instead of a pink wash.",
      "Super admin: the global members list loads again.",
    ],
  },
  {
    version: "0.2.4",
    date: "8 Dec 2026",
    title: "College gyms, smoother joining and a sidebar that stays",
    items: [
      "Approve a join request and set it all up in one step: plan, joining date, next due date, dues, trainer, category and roll number.",
      "Member categories for colleges: hostellers train free (never billed or reminded), day scholars pay. Roll number, department, year and hostel on every member, in filters, CSV import and export.",
      "Payment proof: a UPI transaction ID (UTR) can only be used once, approve many proofs at once, and the receipt shows who verified it.",
      "Fee reminders: WhatsApp the day before the due date, plus reminders on the due date and 1, 3 and 7 days after. Gyms can link their own approved WhatsApp templates to each reminder.",
      "Finance: overdue ageing with one-tap reminders, a collections report by day, method, verifier and category (CSV), and a semester vacation freeze for a whole category.",
      "On tablets and computers the sidebar now stays on every page, and can be collapsed to icons.",
      "Platform: lifetime-free gyms and a full super admin control center for gyms, users, approvals and audit.",
    ],
  },
  {
    version: "0.2.3",
    date: "5 Dec 2026",
    title: "Live notifications and one-tap mode switch",
    items: [
      "Unread badge on the bell, in-app pop-up with sound and vibration, and browser notifications.",
      "Switch between Personal and Gym (or Trainer) mode from the home screen.",
      "Add trainers by REP ID or by scanning the QR on their profile.",
      "Shop picks for your goal, featured deals and ratings.",
      "Simpler workout summary, a profile back button and one Settings page with Light, Dark or System.",
    ],
  },
  {
    version: "0.2.2",
    date: "Dec 2026",
    title: "REP ID for everyone",
    items: [
      "Each user has a short REP ID; gyms invite members and trainers by it and nothing is granted until they accept.",
      "Separate gym and trainer codes; owners no longer create accounts for people.",
      "In-app notifications in personal mode, plus an email verification prompt.",
      "Shop search with more products and categories.",
    ],
  },
];

export default function Page() {
  return (
    <div className="min-h-screen bg-[var(--background)] text-[var(--text)] font-sans antialiased flex flex-col">
      <MarketingNav />

      <main className="flex-1 px-6 pt-32 pb-24">
        <FadeIn>
          <header className="mx-auto max-w-3xl text-center">
            <h1 className="text-4xl sm:text-5xl font-bold text-[var(--text)] mb-4">What&apos;s New</h1>
            <p className="text-lg text-[var(--text-muted)] leading-relaxed">
              Updates, improvements and fixes in Repsi. Installed apps update themselves; the web app at{" "}
              <a href="https://my.repsi.app" className="font-semibold text-[var(--primary)] hover:underline">
                my.repsi.app
              </a>{" "}
              is always the latest.
            </p>
          </header>
        </FadeIn>

        <ol className="mx-auto mt-16 max-w-3xl space-y-12">
          {RELEASES.map((r, i) => (
            <li key={r.version} id={`v${r.version}`} className="scroll-mt-28">
              <FadeIn>
                <article className="rounded-2xl border border-[var(--border)] bg-[var(--surface)] p-6 sm:p-8">
                  <div className="flex flex-wrap items-center gap-3">
                    <span className="rounded-lg bg-[var(--primary-soft)] px-3 py-1 text-sm font-bold text-[var(--primary)]">
                      v{r.version}
                    </span>
                    {i === 0 && (
                      <span className="rounded-lg border border-[var(--border)] px-2.5 py-0.5 text-xs font-semibold text-[var(--text-muted)]">
                        Latest
                      </span>
                    )}
                    <time className="text-sm text-[var(--text-muted)]">{r.date}</time>
                  </div>
                  <h2 className="mt-4 text-xl sm:text-2xl font-bold text-[var(--text)] text-balance">{r.title}</h2>
                  <ul className="mt-5 space-y-3 text-[var(--text-muted)] leading-relaxed">
                    {r.items.map((item) => (
                      <li key={item} className="flex gap-3">
                        <span aria-hidden className="mt-2.5 h-1.5 w-1.5 shrink-0 rounded-full bg-[var(--primary)]" />
                        <span>{item}</span>
                      </li>
                    ))}
                  </ul>
                </article>
              </FadeIn>
            </li>
          ))}
        </ol>
      </main>

      <MarketingFooter />
    </div>
  );
}
