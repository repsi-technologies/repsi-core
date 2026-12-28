/**
 * Public how-to guides at /owner, /trainer and /user. Plain data so the pages stay static and
 * the client guide component only handles search, navigation and checklists.
 * Keep in step with the app: labels here are the ones users see on screen.
 */

export type GuideRole = "owner" | "trainer" | "user";

export type GuideIcon =
  | "rocket" | "layers" | "users" | "wallet" | "dumbbell" | "calendar" | "chart" | "settings"
  | "smartphone" | "help" | "qr" | "clipboard" | "salad" | "activity" | "home" | "bell" | "sparkles"
  | "flag" | "clock";

export type GuideBlock =
  | { type: "text"; text: string }
  | { type: "steps"; items: { title: string; body?: string }[] }
  | { type: "list"; items: string[] }
  | { type: "table"; head: string[]; rows: string[][] }
  | { type: "tip"; text: string }
  | { type: "warn"; text: string }
  | { type: "checklist"; id: string; title: string; items: string[] }
  | { type: "faq"; items: { q: string; a: string }[] }
  | { type: "feeCalculator" };

export type GuideSection = {
  id: string;
  title: string;
  icon: GuideIcon;
  /** Where this is done: the Repsi app, the web dashboard, or both. */
  where?: ("App" | "Web")[];
  summary: string;
  blocks: GuideBlock[];
};

export type Guide = {
  role: GuideRole;
  path: string;
  label: string;
  title: string;
  intro: string;
  minutes: number;
  sections: GuideSection[];
};

const owner: Guide = {
  role: "owner",
  path: "/owner",
  label: "Business owners",
  title: "Run your fitness business on Repsi",
  intro:
    "Set up your gym or studio, bring members in, collect fees and keep the day running, on your phone or the web. Both use the same account and the same data.",
  minutes: 12,
  sections: [
    {
      id: "start",
      title: "Your first day",
      icon: "flag",
      summary: "The five things that get a new gym or studio running. Tick them off as you go; this page remembers.",
      blocks: [
        {
          type: "checklist",
          id: "owner-first-day",
          title: "First day checklist",
          items: [
            "Create your account and finish the setup",
            "Add your membership plans and member sections",
            "Fill in your UPI ID, QR code or bank details",
            "Share your join code or QR with members",
            "Approve your first join request",
          ],
        },
      ],
    },
    {
      id: "setup",
      title: "Setting up your business",
      icon: "rocket",
      where: ["App"],
      summary: "About 10 minutes. Every step saves, so you can stop and come back, and everything can be changed later in Settings.",
      blocks: [
        {
          type: "text",
          text: "Open the Repsi app, enter your mobile number and type the code sent on WhatsApp. Choose **My business** when asked what you want to do. The setup then walks you through ten steps:",
        },
        {
          type: "steps",
          items: [
            { title: "Welcome", body: "A short overview of what comes next." },
            { title: "Verify contact", body: "Confirm your mobile number with a WhatsApp code and your email with an email code. The verified number becomes your business phone." },
            { title: "Business details", body: "Business name, business email (optional), address, city, state and PIN code." },
            { title: "Hours & region", body: "Opening hours, time zone and currency." },
            { title: "Membership plans", body: "At least one plan with a name, price and length, for example Monthly ₹1,000 or Quarterly ₹2,700." },
            { title: "Trainers & features", body: "How many trainers you need and which features you want. Invite trainers now by Repsi ID or QR, or later." },
            { title: "Member sections", body: "Your member groups, such as Morning batch or Hostellers. Each can have its own monthly fee or be marked No fee." },
            { title: "Payment details", body: "UPI ID, UPI number, the name shown on UPI, a payment QR image and bank details. Members see these when they pay." },
            { title: "Branding", body: "Upload your logo." },
            { title: "Launch", body: "Check the summary and open your business." },
          ],
        },
        { type: "tip", text: "Fill in payment details now. Members who cannot see a UPI ID or QR code cannot pay you through the app." },
      ],
    },
    {
      id: "fees-sections",
      title: "Plans, sections and fees",
      icon: "layers",
      where: ["App", "Web"],
      summary: "A member's fee comes from their section when the section has a monthly fee, and from the plan price otherwise.",
      blocks: [
        {
          type: "table",
          head: ["Section fee setting", "What the member owes on approval", "Example"],
          rows: [
            ["Monthly fee set", "Section fee × the plan's months", "Hostellers at ₹500 a month on a 3-month plan owe ₹1,500"],
            ["No fee", "Nothing, never billed or reminded", "Staff family"],
            ["Empty", "The plan price", "Morning batch on the ₹1,000 Monthly plan owes ₹1,000"],
          ],
        },
        { type: "feeCalculator" },
        {
          type: "list",
          items: [
            "**App:** open Member sections. Tap a section to rename it, set its fee or archive it. Built-in sections have a ₹ button for the fee.",
            "**Web:** Business settings → **Member Sections & Fees**. Edit names and fees on each row, archive or restore, or add a new section.",
            "**While approving:** choose **+ New section…** to create one on the spot.",
          ],
        },
        { type: "warn", text: "A changed fee applies to members approved from then on. Members already approved keep the amount set when they joined." },
      ],
    },
    {
      id: "members",
      title: "Members and join requests",
      icon: "users",
      where: ["App", "Web"],
      summary: "Members join with your join code or QR, and nobody gets in until you approve them.",
      blocks: [
        {
          type: "text",
          text: "In the app open **More → Join code and requests**. You get a QR code to print at the desk, your **join code**, a **trainer code** (TR- plus your join code) and **Copy join link** for WhatsApp groups.",
        },
        {
          type: "steps",
          items: [
            { title: "The member joins", body: "They sign in with their mobile number, open Profile → Join a gym or studio, and scan your QR or type your code." },
            { title: "You get a request", body: "It appears under Waiting for approval, and you get a notification." },
            { title: "Choose the details", body: "Pick the plan, the trainer (optional) and the section. The amount due fills in from the section fee or plan price; change it if you agreed something else." },
            { title: "Approve", body: "The membership starts and the fee shows on the member's home screen. Reject declines the request." },
          ],
        },
        {
          type: "list",
          items: [
            "**Walk-ins without the app:** add them from Members on the web.",
            "**Export:** download the member list as a CSV. Pick a section in the filter first to export only that group.",
            "Members who used Repsi on their own before keep their personal history. Your gym or studio's features are added to their app.",
          ],
        },
      ],
    },
    {
      id: "payments",
      title: "Collecting fees",
      icon: "wallet",
      where: ["App", "Web"],
      summary: "Members pay you directly by UPI, QR or bank transfer, send a screenshot, and you approve it. Repsi never holds the money.",
      blocks: [
        {
          type: "steps",
          items: [
            { title: "Member taps Pay now", body: "The fee due shows on their home screen with your payment details." },
            { title: "They pay and send proof", body: "Submit Payment Proof: amount, payment mode and the payment screenshot. Repsi reads the screenshot and fills in the UTR." },
            { title: "You review", body: "Open Payment approvals in the app or Payments on the web, look at the screenshot and amount." },
            { title: "Approve or reject", body: "Approve marks the fee paid and the member can download a receipt. Reject asks for a reason the member sees, and they can send a new proof." },
          ],
        },
        {
          type: "table",
          head: ["Check proof warning", "What it means", "What to do"],
          rows: [
            ["Not a payment receipt", "The image does not look like a payment screen", "Ask for the real screenshot"],
            ["Payment not successful", "The screenshot shows a failed or pending payment", "Check your bank app before approving"],
            ["Amount differs from dues", "Paid amount is not what the member owes", "Approve a part payment you agreed, otherwise reject"],
            ["Amount differs from entered", "Screenshot amount and typed amount differ", "Check which amount reached you"],
            ["UTR differs", "Typed reference does not match the screenshot", "Check the UTR in your bank app"],
            ["UTR already used", "This reference was on an earlier proof", "Possible duplicate, check before approving"],
          ],
        },
        { type: "tip", text: "Warnings never block you. When in doubt, open your bank or UPI app and check the money arrived." },
        {
          type: "list",
          items: [
            "**Cash at the desk:** record it yourself from Payments → Record payment.",
            "**Who owes what:** the dashboard's **Members owe** tile shows the total due and overdue. Tap it for the dues list, and filter by section.",
            "**Reminders:** Remind sends a fee reminder to everyone in the list, or one section. **Send me a test reminder** sends it only to you and says whether WhatsApp is ready.",
            "**Skipped members:** after sending, Repsi says why anyone was not reached: no app account, no phone, WhatsApp off, already reminded today, or another section.",
            "**Day close:** Receipts & Day Close on the web lists the day's collections to match against cash and your bank.",
          ],
        },
      ],
    },
    {
      id: "trainers",
      title: "Trainers and staff",
      icon: "dumbbell",
      where: ["App", "Web"],
      summary: "Trainers join with their Repsi ID or your trainer code. Staff and roles are managed in Team & Roles.",
      blocks: [
        {
          type: "list",
          items: [
            "**Invite by Repsi ID:** every Repsi user has a Repsi ID with a QR on their profile. Enter it or scan it; they accept in their app.",
            "**Trainer code:** give trainers TR- plus your join code. They type it in Join a gym or studio and you approve them.",
            "**Assign a trainer** when approving a member, or later from the member's profile.",
          ],
        },
        {
          type: "table",
          head: ["Role", "Can do"],
          rows: [
            ["Owner", "Everything, including settings, billing, fees and team"],
            ["Staff", "Front desk: members, check-in and payments"],
            ["Trainer", "Assigned clients, workouts, diet plans, schedule, check-in and messages"],
            ["Member", "Their own membership, fees, workouts, diet, progress and QR pass"],
          ],
        },
      ],
    },
    {
      id: "daily",
      title: "Daily running",
      icon: "calendar",
      where: ["App", "Web"],
      summary: "Most days need three things: check members in, approve proofs and act on expiring memberships.",
      blocks: [
        {
          type: "text",
          text: "Each member has a **QR pass** in their app. Scan it at the desk, or search the member and tap **Check in**. Open a member's profile to renew, extend, freeze or cancel a membership, or change their section or trainer. Every change is kept in their history.",
        },
        {
          type: "checklist",
          id: "owner-daily",
          title: "Daily routine",
          items: [
            "Approve or reject new payment proofs",
            "Approve new join requests",
            "Check who expires this week",
            "Close the day in Receipts & Day Close",
          ],
        },
      ],
    },
    {
      id: "reports",
      title: "Dashboard and reports",
      icon: "chart",
      where: ["Web"],
      summary: "The dashboard shows the state of the business at a glance; the rest of the sidebar goes deeper.",
      blocks: [
        {
          type: "table",
          head: ["Screen", "What it shows"],
          rows: [
            ["Dashboard", "Active members, check-ins, collections, Members owe, expiring memberships"],
            ["Payments", "Proofs waiting for review and all recorded payments"],
            ["Receipts & Day Close", "Dues by member and section, reminders, the day's collections"],
            ["Reports", "Revenue, members, attendance and renewals over time"],
            ["Broadcasts", "One message to all members or a group"],
            ["Activity", "A log of who changed what"],
          ],
        },
      ],
    },
    {
      id: "settings",
      title: "Settings and help",
      icon: "settings",
      where: ["Web"],
      summary: "Everything from setup can be changed under Business settings.",
      blocks: [
        {
          type: "table",
          head: ["Settings tab", "What you change"],
          rows: [
            ["Business Profile", "Business name, address, contact details, logo"],
            ["Hours & Preferences", "Opening hours, time zone, currency"],
            ["Team & Access", "Staff, trainers and their roles"],
            ["Member Sections & Fees", "Sections, monthly fees, No fee sections"],
            ["Payments & Collections", "UPI ID, QR code and bank details shown to members"],
          ],
        },
        {
          type: "faq",
          items: [
            { q: "A member cannot find my business", a: "Send the join link from Join code and requests, or check they typed the join code exactly." },
            { q: "A member shows the wrong amount due", a: "Check their section fee and plan. A new section fee only applies to members approved after the change." },
            { q: "A reminder did not reach a member", a: "Read the reason shown after sending. Usually the member has no app account, no phone number, or WhatsApp reminders off." },
            { q: "WhatsApp messages are not sent", a: "Use Send me a test reminder. It tells you whether WhatsApp is ready for your business." },
            { q: "A proof has a warning but the money arrived", a: "Check your bank or UPI app and approve. Warnings are advice, not a block." },
          ],
        },
      ],
    },
  ],
};

const trainer: Guide = {
  role: "trainer",
  path: "/trainer",
  label: "Trainers",
  title: "Coach your clients on Repsi",
  intro:
    "Join a gym or studio, see your clients, build their workout and diet plans, run sessions and mark attendance, all from the same app you train with.",
  minutes: 7,
  sections: [
    {
      id: "start",
      title: "Getting started",
      icon: "flag",
      summary: "Your account is yours, the gym or studio adds you. Tick these off as you go; this page remembers.",
      blocks: [
        {
          type: "checklist",
          id: "trainer-start",
          title: "Getting started checklist",
          items: [
            "Sign in to the Repsi app with your mobile number",
            "Join your gym or studio with its trainer code, or accept its invite",
            "Open your client list",
            "Create a workout plan and assign it to a client",
            "Clock in for your first shift",
          ],
        },
      ],
    },
    {
      id: "join",
      title: "Joining a gym or studio",
      icon: "qr",
      where: ["App"],
      summary: "Two ways in, both approved by the owner.",
      blocks: [
        {
          type: "steps",
          items: [
            { title: "Sign in", body: "Install Repsi and sign in with your mobile number and the WhatsApp code." },
            { title: "Share your Repsi ID, or use the trainer code", body: "Your Repsi ID and its QR are on your profile. The owner can invite you with it. Or open Join a gym or studio and type the trainer code (TR- plus the gym code)." },
            { title: "Wait for approval", body: "The owner approves you, and the trainer tools appear in your app." },
          ],
        },
        { type: "tip", text: "Use the Personal | Trainer switch to move between your own training and your coaching tools. Your own workouts stay private to you." },
      ],
    },
    {
      id: "clients",
      title: "Your clients",
      icon: "users",
      where: ["App", "Web"],
      summary: "Members assigned to you by the business, or who asked for you.",
      blocks: [
        {
          type: "list",
          items: [
            "**Clients** lists everyone assigned to you. Open a client for their goal, plan, attendance and progress.",
            "Members without a trainer can ask the business for one. The owner assigns them, and they appear in your list.",
            "**Messages** keeps your chats with clients in one place.",
          ],
        },
      ],
    },
    {
      id: "plans",
      title: "Workout and diet plans",
      icon: "clipboard",
      where: ["App", "Web"],
      summary: "Build a plan once and assign it to one client or many.",
      blocks: [
        {
          type: "steps",
          items: [
            { title: "Create a workout", body: "Open Plans and create a workout: exercises, sets, reps and rest." },
            { title: "Assign it", body: "Choose the clients who should follow it. They see it as Trainer plan on their home screen." },
            { title: "Add a diet plan", body: "Write a diet plan, or generate nutrition targets matched to the workout and adjust them." },
            { title: "Check progress", body: "Client details show logged workouts, attendance and body measurements." },
          ],
        },
      ],
    },
    {
      id: "sessions",
      title: "Sessions and schedule",
      icon: "calendar",
      where: ["App", "Web"],
      summary: "Your booked sessions and classes in one schedule.",
      blocks: [
        {
          type: "list",
          items: [
            "**Schedule** shows upcoming sessions. Mark each one completed or cancelled.",
            "**Classes** lists group classes you run and who booked them.",
          ],
        },
      ],
    },
    {
      id: "attendance",
      title: "Shifts and attendance",
      icon: "clock",
      where: ["App"],
      summary: "Clock in for your shift and check members in from the floor.",
      blocks: [
        {
          type: "list",
          items: [
            "Tap **Clock In for Duty** at the start of your shift and **Clock Out** at the end. **My shift attendance** shows your history.",
            "Use **Mark Member Attendance** to scan a member's QR pass when the front desk is busy.",
          ],
        },
        {
          type: "faq",
          items: [
            { q: "I joined but see no trainer tools", a: "The owner has not approved you yet. Ask them to check Join code and requests." },
            { q: "A client is missing from my list", a: "The owner assigns clients. Ask them to set you as the member's trainer." },
            { q: "Can I keep training myself?", a: "Yes. Switch to Personal to log your own workouts, food and activity." },
          ],
        },
      ],
    },
  ],
};

const user: Guide = {
  role: "user",
  path: "/user",
  label: "Members & personal",
  title: "Train on your own with Repsi",
  intro:
    "Track workouts, food, water and activity on your own, for free. Join a gym or studio whenever you like: its pass, fees and trainer are added to the same app.",
  minutes: 6,
  sections: [
    {
      id: "start",
      title: "Getting started",
      icon: "flag",
      summary: "Two minutes to your first workout. Tick these off as you go; this page remembers.",
      blocks: [
        {
          type: "checklist",
          id: "user-start",
          title: "Getting started checklist",
          items: [
            "Sign up with your mobile number",
            "Choose Track my own fitness and answer the 4 quick questions",
            "Log a glass of water on Home",
            "Plan your week in Workouts",
            "Log your first meal in Nutrition",
          ],
        },
      ],
    },
    {
      id: "signup",
      title: "Signing up",
      icon: "rocket",
      where: ["App"],
      summary: "No membership needed. Your data is yours and stays with you.",
      blocks: [
        {
          type: "steps",
          items: [
            { title: "Sign in", body: "Enter your mobile number and the code sent on WhatsApp, then your name." },
            { title: "Choose Track my own fitness", body: "Or join your gym or studio straight away if you have its code." },
            { title: "Answer 4 quick questions", body: "About you (optional body details for a calorie estimate), your goal, your level and preferences. You can skip any of it." },
          ],
        },
      ],
    },
    {
      id: "home",
      title: "Home and activity",
      icon: "home",
      where: ["App"],
      summary: "Your day at a glance, with one tap to start moving.",
      blocks: [
        {
          type: "list",
          items: [
            "**Home** shows today's steps, water, workouts this week and milestones. Tap **+ 250 ml** to log water.",
            "**Quick access:** Start Walk, Start Run or Gym Workout.",
            "**Activity** records runs, walks and rides with GPS, keeps your streak, personal records and history.",
            "**Steps** sync from Health Connect on Android. On other devices, log steps or a walk yourself.",
            "**Android widget:** add the Repsi widget to your home screen for steps, streak and water.",
          ],
        },
      ],
    },
    {
      id: "workouts",
      title: "Workouts",
      icon: "dumbbell",
      where: ["App"],
      summary: "Plan your week and log every session.",
      blocks: [
        {
          type: "list",
          items: [
            "**My week:** plan what you train each day, for example Monday chest and biceps. Tap **Suggest** and Repsi plans a week for your goal.",
            "The calendar marks the days you trained and keeps your workout streak.",
            "Log strength sets to track personal records and estimated one-rep max automatically.",
            "**AI Coach** answers training questions and can adjust your plan.",
          ],
        },
      ],
    },
    {
      id: "nutrition",
      title: "Nutrition",
      icon: "salad",
      where: ["App"],
      summary: "A daily calorie goal from your profile, and quick logging for meals and water.",
      blocks: [
        {
          type: "list",
          items: [
            "See your goal, what you have eaten and what remains, with protein, carbs and fat.",
            "Tap **+** on Breakfast, Lunch, Dinner or Snacks to log food.",
            "**Hydration:** +150 ml, +250 ml or +500 ml, or edit your daily water goal.",
          ],
        },
      ],
    },
    {
      id: "gym",
      title: "Joining a gym or studio",
      icon: "qr",
      where: ["App"],
      summary: "Join any time. Your personal history comes with you.",
      blocks: [
        {
          type: "steps",
          items: [
            { title: "Open Profile → Join a gym or studio", body: "Scan its QR or type its code. Add a note such as your batch." },
            { title: "Wait for approval", body: "The owner approves you with your plan, section and trainer." },
            { title: "Your gym or studio appears in your app", body: "QR pass for check-in, Fees, your trainer, the trainer's workout and diet plans, and membership cards on Home." },
          ],
        },
      ],
    },
    {
      id: "fees",
      title: "Paying your fees",
      icon: "wallet",
      where: ["App"],
      summary: "Pay the business directly, send the screenshot, and track it until it is approved.",
      blocks: [
        {
          type: "steps",
          items: [
            { title: "Tap Pay now", body: "Your fee due shows on Home. The business's UPI ID, QR and bank details are on the next screen." },
            { title: "Pay with any UPI app", body: "Or by bank transfer. Take a screenshot of the success screen." },
            { title: "Submit Payment Proof", body: "Attach the screenshot. Repsi reads it and fills in the UTR for you. Check the amount and send." },
            { title: "Track it", body: "It shows Under review until the owner approves it. If they reject it, you see why and can send a new one." },
            { title: "Download your receipt", body: "Every paid fee has a PDF receipt on your payments page." },
          ],
        },
        { type: "tip", text: "WhatsApp fee reminders can be turned on or off on the payments page. In-app notifications always reach you." },
      ],
    },
    {
      id: "help",
      title: "Profile and help",
      icon: "help",
      where: ["App"],
      summary: "Your Repsi ID, goals, connected services and notifications live in Profile.",
      blocks: [
        {
          type: "faq",
          items: [
            { q: "What is my Repsi ID?", a: "Your Repsi identity, shown on your profile with a QR code. Businesses use it to invite you as a trainer." },
            { q: "Will I lose my data if I leave a gym or studio?", a: "No. Your personal workouts, food and activity stay with you. Only that business's pass, fees and trainer disappear." },
            { q: "Steps show 0", a: "On Android, open Profile → Steps & Health Connect and allow access. Elsewhere, log steps or a walk yourself." },
            { q: "Can I use my own AI key?", a: "Yes. Profile → Connect your own AI." },
          ],
        },
      ],
    },
  ],
};

export const GUIDES: Record<GuideRole, Guide> = { owner, trainer, user };
export const GUIDE_ORDER: GuideRole[] = ["owner", "trainer", "user"];
