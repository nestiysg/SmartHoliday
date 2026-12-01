# My Holiday by Nestiy: Google Play submission

Everything to fill in on Google Play Console, in order. Package `com.nestiy.smartholiday`.
Same approach as the App Store (and My Wallet): the **free companion of nestiy.com**, no in-app
purchases, no prices, plans, memberships or links to buy. Accounts have usage limits set by the
website; when one is reached the app only says which limit, plus
the plain-text line "Manage your account at nestiy.com" (not a link).

## 0. Before you start

- [ ] Website v112 or later is live (the website team's `main` is at v113).
- [ ] The **.aab**: download **my-holiday-aab** from the latest "Android release (.aab)" run in
      GitHub Actions (version code = 100 + run number). It is signed with your upload key
      (`MY-HOLIDAY-ANDROID-KEY.txt`, in the GitHub secrets).
- [ ] The same **demo account** as for App Review (e.g. `appreview@nestiy.com`), with one trip and
      one Travel Bag document, and trip plans left this month.
- [ ] **Google sign-in:** in Google Cloud (APIs & Services → Credentials → the Android OAuth client
      for `com.nestiy.smartholiday`) add the upload key's SHA-1
      `D1:25:C7:FE:0D:CF:06:EE:FE:11:F1:B8:50:23:C8:C9:89:1D:5A:69` and, after the first upload,
      Play's app signing key SHA-1 (Play Console → Test and release → App integrity). Until then,
      Google sign-in fails on Play builds; email sign-in works.

## 1. The app on Play Console

The Play app already exists with package `com.nestiy.smartholiday` (it can never change), so
upload this bundle as an **update** to it. For a brand-new Play app (All apps → Create app):

| Field | Value |
| --- | --- |
| App name (30 max) | `My Holiday by Nestiy` |
| Default language | English (United Kingdom) – en-GB |
| App or game | App |
| Free or paid | Free |
| Declarations | Tick Developer Program Policies and US export laws |

## 2. App content (Policy and programmes → App content)

| Section | Answer |
| --- | --- |
| Privacy policy | `https://www.nestiy.com/privacy-policy.html` |
| App access | **All or some functionality is restricted** → add instructions: name "Demo account", the demo email and password, note: "Sign in with email on the first screen. The account has a sample trip (Explore → View your trip) with a plan, checklist and Travel Bag." |
| Ads | **No**, my app does not contain ads |
| Content rating | See section 3 → Everyone / PEGI 3 |
| Target audience | **18 and over** only. "Could the app appeal to children?": No |
| News app | No |
| Data safety | See section 4 |
| Government app | No |
| Financial features | My app doesn't provide any financial features |
| Health | My app does not have any health features |
| Advertising ID | **No** (the app has no ads or analytics; it does not use the advertising ID) |
| Photo and video permissions | Not asked: the app doesn't request photo, video or media library access (it uses the system photo picker) |
| Foreground service permissions | Not asked: the app declares none |

## 3. Content rating questionnaire (IARC)

- Email: your contact email. Category: **All other app types** (utility, productivity, communication or other).
- Violence, fear, sexuality, language, controlled substances, crude humour, gambling: **No** to all.
- Do users interact or exchange content with other users? **No** (trips are private; sharing the
  travel globe only opens another app the user chooses).
- Does the app share the user's current physical location with other users? **No**.
- Does the app allow users to purchase digital goods? **No**.
- Is the app a web browser or search engine? **No** (links open the user's browser).
- Result: Everyone (ESRB), PEGI 3, USK 0, and so on.

## 4. Data safety

**Overview**

| Question | Answer |
| --- | --- |
| Does your app collect or share any of the required user data types? | Yes |
| Is all of the user data collected by your app encrypted in transit? | Yes (HTTPS only) |
| Which ways do you provide for users to request their data is deleted? | In the app (Profile → Delete account) **and** the web link `https://www.nestiy.com/delete-account.html` |

**Data types** (collected, **not shared**: our AI and hosting providers process data for us as
service providers, which Play doesn't count as sharing; not processed ephemerally):

| Category → type | Required or optional | Purposes |
| --- | --- | --- |
| Personal info → Name | Required | App functionality, Account management |
| Personal info → Email address | Required | App functionality, Account management |
| Personal info → User IDs | Required | App functionality, Account management |
| Photos and videos → Photos | Optional (Travel Bag) | App functionality |
| Files and docs → Files and docs | Optional (Travel Bag PDFs) | App functionality |
| App activity → Other user-generated content | Required (trip details, plans, checklist, notes) | App functionality |

**Don't tick:** Location ("Get there" uses the phone's location only on the phone; it is never
sent), Financial info, Health, Messages, Audio, Contacts, Calendar, Web browsing, App activity →
App interactions / In-app search history, App info and performance, Device or other IDs.

## 5. Main store listing (Grow users → Store presence → Main store listing)

| Field | Value |
| --- | --- |
| App name (30 max) | `My Holiday by Nestiy` |
| Short description (80 max) | `Plan a whole trip in one sentence: days, flights, hotels, checklist and tickets.` |
| App icon | `store/play/icon-512.png` (512 × 512) |
| Feature graphic | `store/play/feature-graphic.png` (1024 × 500) |
| Phone screenshots | `store/play/phone/` 01, 02, 03, 04, 05, 06, 08, 09 (1080 × 1920; Play takes up to 8; leave out 07 and 10 or swap as you like) |
| Tablet screenshots | Not needed |

### Full description (4000 max)

My Holiday is the free mobile companion of nestiy.com: same Nestiy account, same trips. Plan your whole trip from one sentence, with Nestiy, your friendly travel helper, by your side.

PLAN A WHOLE TRIP IN ONE SENTENCE
• Say where, when, who's going and your budget, like "Japan for 2, SGD 6,000, 7 days"
• Get a day-by-day plan with morning, afternoon and evening ideas, tips and popular places nearby
• See the likely total for your trip and whether it fits your budget
• Pick a theme, like family with kids, adventure or relax, or type your own, like "street food and night markets", and every day fits it
• Rename a day or change it, then update the plan in one tap
• Leave the app while Nestiy plans: you get a notification when your trip is ready

FLIGHTS AND HOTELS FOR YOUR DATES
• Suggested flights and hotels with typical fares and room rates for your dates
• Links to check today's live fares on Google Flights and Google Hotels
• Visa notes for your nationality and the season's festivals

A CHECKLIST MADE FOR YOUR TRIP
• Documents, money, packing, electronics and more, made for where and when you travel
• Tick items as you go, add your own, remove what you don't need

YOUR TRAVEL BAG
• Keep e-tickets, bookings, passport copies and links together for each trip
• Scan with the camera or add a PDF or photo
• Only you can see it

NESTIY'S SHOT
• For each day, the photo spots people love most, including ones locals and photographers know
• Where to stand, the camera angle, the best light and a pose, shown in an original picture of Nestiy
• Get there from where you are, or see people's photos of the spot on the web

TODAY'S EXCHANGE RATE
• Your home currency against the trip's currencies, on top of your trip, with a quick converter

YOUR DAY, ALL IN ONE PLACE
• Open any day of your trip to see its plan, tonight's stay and the day's tickets together
• Add where you stay, a hotel or home, and get the way back to it from wherever you are
• Pick the day's tickets and bookings from your Travel Bag, or add new ones, one tap away

GET THERE, YOUR WAY
• On your trip, pick a place or search one and see how to get there from where you are
• Walking, public transport and taxi, each with the time it takes and the usual fare
• Open Google Maps for step-by-step directions from where you are

EVERY TRIP, EVEN OFFLINE
• Turn a trip offline to keep its plan, checklist and Travel Bag on your phone, encrypted
• Changes you make offline are sent when you're back online

YOUR TRAVEL GLOBE
• Every trip pinned on a 3D globe, with countries visited and planned
• Share it to WhatsApp, Instagram, Facebook, X, LinkedIn, Telegram or email

ONE ACCOUNT, EVERYWHERE
• Sign in with Google or email, or create a free Nestiy account in the app
• Your trips sync with nestiy.com: start a trip here, finish it on the web
• Download any plan as a PDF
• Light and dark themes, no ads, no tracking

Terms of Use: https://www.nestiy.com/terms.html
Privacy Policy: https://www.nestiy.com/privacy-policy.html

Questions or ideas? Write to hello@nestiy.com. We'd love to hear from you.

### Store settings (Store presence → Store settings)

| Field | Value |
| --- | --- |
| App category | Travel & Local |
| Tags | Travel, Trip planner, Travel guide (pick up to 5 that Play offers) |
| Contact email | `hello@nestiy.com` |
| Website | `https://www.nestiy.com` |
| Phone | optional |

## 6. Release

1. **Test and release → Testing → Internal testing → Create new release.** Keep Play App Signing
   (Google manages the app signing key). Upload the **.aab**. Release name: the version code.
   Release notes (en-GB): `First release of My Holiday on Android.`
2. Add yourself as a tester and install it from the Play link; try email sign-in, a trip, the
   Travel Bag and "Get there". Then add Play's app signing SHA-1 to Google Cloud (step 0).
3. **Production → Create new release** → add the same bundle from the library → countries: all
   (or the ones you want) → **Send for review**.

If your developer account is a **personal** account created after 13 Nov 2023, Google first asks
for a **closed test with at least 12 testers for 14 days** before you can apply for production:
use Testing → Closed testing, add 12+ testers (emails or a Google group), keep it running 14 days,
then apply for production access from the Dashboard.

## 7. Things Play review checks (all done in the app)

| Policy | How My Holiday meets it |
| --- | --- |
| Payments | No in-app purchases, prices, plans or links to buy |
| User data / account deletion | In-app deletion and `delete-account.html` |
| Photo and video permissions | No media permissions (system photo picker) |
| Location | Only while using "Get there", on the phone; disclosed in the app and the privacy policy (section 18) |
| AI-generated content | Plans are labelled AI-researched estimates; the terms accepted before the first plan name the AI providers |
| Target audience | 18+, no ads |
