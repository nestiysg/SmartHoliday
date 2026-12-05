# My Holiday by Nestiy: App Store submission

Everything to do and paste in App Store Connect, in order. Bundle ID `com.nestiy.myholiday`,
version 1.0.0, **iPhone only**.

My Holiday is the **free mobile companion of nestiy.com** (App Review guideline 3.1.3(f), "Free
stand-alone apps"): same Nestiy account, same trips. The app has **no in-app purchases** and never
mentions plans, prices, memberships or buying, nor links to buy anything on the website. Accounts
have usage limits that the website sets; when one is reached the app only says which limit was
reached, plus the plain-text line "Manage your account at nestiy.com" (not a link). This is the method My Wallet used to pass App Review on the first try (Oct 2026).

## 0. Before you start (do these first)

- [ ] **Website v112 or later is live** (the website team's `main` is at v113). Check
      nestiy.com Admin shows 112 or higher. It has everything the app uses: background plans,
      "Get there" fares, each day's stay and documents, Nestiy's shot, exchange rates, trip themes
      and themes in your own words, and Privacy Policy sections 15 and 18 ("My Holiday (iPhone
      and Android app)", no payments in the app, the AI providers, location used only on the
      phone). Nestiy's shot and own-words themes need `gemini_api_key` in the live config.
- [ ] **Newest TestFlight build: 115** (uploaded 23 Nov 2026): no in-app purchases, iPhone only,
      Eggi as Nestiy, trip themes in your own words.
- [ ] **Sign in with Apple works**: `com.nestiy.myholiday` is in `apple_client_ids` in the live
      `api/config.php` (it is in the template). Try it once on the TestFlight build.
- [ ] **Demo account for App Review** on nestiy.com, e.g. `appreview@nestiy.com` with a strong
      password. Sign in on nestiy.com, make one trip plan (e.g. "Japan for 2, SGD 6,000, 7 days")
      and add one PDF or photo to its Travel Bag. Then sign in to it once on the TestFlight build.
      Make sure it still has trip plans left this month, so the reviewer can make one.
- [ ] **No In-App Purchases on this version.** If you created "Pro 1 month" / "Pro 12 months"
      under Monetization → In-App Purchases, leave them unsubmitted (or remove them). Don't tick
      any In-App Purchase on the version page.
- [ ] If a version with In-App Purchases is still **waiting for review**, remove it from review
      (the version page → Remove from Review) and submit the new build instead.

## 1. App Information (General → App Information)

| Field | Value |
| --- | --- |
| Name (30 max) | `My Holiday by Nestiy` (if "My Holiday" alone is free, you can use it; App Store names must be unique) |
| Subtitle (30 max) | `AI trip planner & checklist` |
| Primary category | Travel |
| Secondary category | Productivity |
| Content rights | "No, it does not contain, show, or access third-party content" (the plans are written for the user; links open the airline, hotel or Google page in a browser) |
| Age rating | 4+ (answers in section 3) |

App Store Server Notifications: not needed (no purchases in the app).

## 2. Pricing and Availability

- App price: **Free** (USD 0). No in-app purchases.
- Availability: all countries and regions (or the ones you want).
- iPhone apps on Apple silicon Macs: "Make available" is fine.

## 3. Age Rating (App Information → Age Rating → Edit)

Answer **None** / **No** to everything:

| Question | Answer |
| --- | --- |
| Parental controls, age assurance | No |
| Unrestricted web access | No (links open only the pages in a plan: airlines, hotels, Google Flights/Hotels, nestiy.com) |
| User-generated content shared with others | No (each user's trips are private; a shared globe is a picture with counts only) |
| Messaging or chat | No |
| Advertising | No |
| Violence, sexual content, profanity, horror, drugs, alcohol, tobacco | None |
| Medical or wellness topics | No |
| Gambling, simulated gambling, contests, loot boxes | None / No |

Result: **4+**.

## 4. App Privacy (left menu → App Privacy)

- **Privacy Policy URL:** `https://www.nestiy.com/privacy-policy.html` (sections 15 and 18)
- **Do you or your third-party partners collect data from this app?** Yes

Choose these data types. For **every** one the answers are the same:
*Used for:* **App Functionality** only. *Linked to the user's identity:* **Yes**.
*Used for tracking:* **No**.

| Category | Data type | Why |
| --- | --- | --- |
| Contact Info | Name | The account's display name |
| Contact Info | Email Address | The account's sign-in email |
| User Content | Photos or Videos | Ticket, passport and booking photos the user adds to the Travel Bag |
| User Content | Other User Content | Trip details (destinations, dates, budget, travellers, home city, nationality), plans, checklist ticks, Travel Bag documents and links |
| Identifiers | User ID | The Nestiy account ID |

If you chose **Purchases** or **Payment Info** before, remove them. Don't choose: Location ("Get
there" reads the phone's location only on the phone to work out distances, and never sends it:
Apple counts only data sent off the device; "travelling from" is typed or picked by the user), Contacts,
Health, Financial Info, Purchases, Browsing or Search History, Diagnostics, Device ID,
Advertising Data, Sensitive Info.

**Also add (iPhone install counting, Dec 2026):** Usage Data → **Product Interaction**. *Used for:*
**Analytics** and **Third-Party Advertising** (measuring installs from our Google Ads). *Linked to the
user's identity:* **No**. *Used for tracking:* **No**. (Firebase Analytics without Apple's advertising
identifier; Privacy Policy section 18, website v146.)

**Tracking:** No (no ads in the app, no advertising identifier, no tracking prompt, no data brokers).

## 5. Version page (1.0 Prepare for Submission)

### Screenshots

Upload in order, 01 to 10. They're the real app screens with sample data
(`test/store_screenshots_test.dart`, framed by `store/frame.py`). There are none of a price or
purchase screen. Delete any older Pro or iPad screenshots from the version.

| Tab in App Store Connect | Folder | Size | |
| --- | --- | --- | --- |
| iPhone 6.9" (or "iPhone with Dynamic Island, large") | `store/appstore/iphone-large/` | 1320 × 2868 | required |
| iPhone 6.3" (or "iPhone with Dynamic Island, medium") | `store/appstore/iphone/` | 1206 × 2622 | optional (App Store Connect can scale the 6.9" ones) |
| iPad | — | — | not needed: the app is iPhone-only |

| # | Caption |
| --- | --- |
| 01 | Plan a whole trip in one sentence |
| 02 | Your trip, planned for you |
| 03 | Day by day, every detail |
| 04 | Flights and hotels, priced |
| 05 | A checklist made for you |
| 06 | Every ticket, in one bag |
| 07 | Every trip, even offline |
| 08 | Your travel globe |
| 09 | Get there, your way |
| 10 | Light and dark themes |

To make them again after the app changes:

```bash
flutter test test/store_screenshots_test.dart --update-goldens --dart-define=STORE_SHOTS=../store/raw
python3 store/frame.py
```

### Header and Search Results (Product Page Information)

Optional, as in Smart Office: App Store Connect → the version page → Product Page Information →
Header / Search Results. Without them the App Store shows the screenshots.
`python3 store/creative.py` makes them (after the screenshots), with Eggi in the middle where every
device shows it.

| Tab | File | Size |
| --- | --- | --- |
| Header | `store/appstore/creative/header.png` | 3840 × 1646 (21:9) |
| Search Results | `store/appstore/creative/search-results.png` | 3840 × 2560 (3:2) |

The App Store icon comes from the build; `store/appstore/app-icon-1024.png` is a copy if a form
asks for it.

### Promotional text (170 max)

The free companion of nestiy.com. Plan a whole trip from one sentence, keep tickets in your Travel Bag, and take it all with you, even offline.

### Description (4000 max)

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
• Sign in with Apple, Google or email, or create a free Nestiy account in the app
• Your trips sync with nestiy.com: start a trip here, finish it on the web
• Download any plan as a PDF
• Light and dark themes, no ads, no tracking

Terms of Use: https://www.nestiy.com/terms.html
Privacy Policy: https://www.nestiy.com/privacy-policy.html

Questions or ideas? Write to hello@nestiy.com. We'd love to hear from you.

### Keywords (100 max, comma separated, no spaces)

trip,planner,travel,itinerary,vacation,AI,packing,checklist,flights,hotels,offline,globe,budget

### URLs and copyright

| Field | Value |
| --- | --- |
| Support URL | `https://www.nestiy.com/#contact` |
| Marketing URL (optional) | `https://www.nestiy.com/smart-holiday.html` |
| Copyright | `2026 Nestiy` |

### What's New

Leave empty for version 1.0.0.

### Build

Build → **+** → build **115** (or a newer TestFlight build). Export compliance isn't asked:
`ITSAppUsesNonExemptEncryption` is `NO` in the app (it uses the HTTPS built into iOS, and its
offline encryption only protects the user's own trips on the phone, which is exempt).

### In-App Purchases and Subscriptions

Leave this section empty: don't add any In-App Purchase or subscription to this version.

### App Review Information

- **Sign-in required:** Yes
- **User name / Password:** the demo account from step 0.
- **Contact information:** your first and last name, phone number and email.
- **Notes** (paste):

> My Holiday is the free mobile companion of nestiy.com (our My Holiday trip planner): it uses the same Nestiy account and the same trips as the website. The demo account above has a sample trip with a plan and a Travel Bag document.
>
> Account limits: the app contains no in-app purchases and no prices, plans, memberships, or links or calls to action to buy anything (guideline 3.1.3(f)). Nestiy accounts have usage limits (new AI trip plans per month, and storage for Travel Bag documents), which the website sets for each account. When one is reached, the app only shows a notice saying which limit was reached and the plain-text line "Manage your account at nestiy.com" (not a link).
>
> Sign in with Apple, Google and email are on the sign-in screen; a free account can also be created there. To delete an account: Profile → Delete account.
> The camera is used only to scan tickets or passports into the Travel Bag; Photos access is used to add a photo, and to save the travel globe picture when sharing to Instagram.
>
> Location: "Get there" (on a trip's page) uses the phone's location only on the phone, to show how far a place is and estimate the time and fare on foot, by public transport and by taxi; the location is never sent to our servers. "Open in Google Maps" opens Google Maps with the place as the destination, and Google Maps starts from where the phone is.
> Notifications: only "Your trip is ready" when a trip plan finishes while the app is in the background (no marketing, no push server).
> Nestiy's shot (a day of a trip): the photo spots are described by our AI from public web search, and each picture is an original illustration of our character Nestiy (Eggi) drawn by AI for the guide; no one's photos are copied or shown. "See people's photos" opens a web search in the browser.
> AI: trip plans, theme changes (including a theme the user types, e.g. "street food and night markets") and Nestiy's shot are made by our server with our AI providers, Anthropic (Claude) and Google (Gemini, with Google Search). Before the first plan the app asks the user to accept the My Holiday terms, which say this; the Privacy Policy (sections 15 and 18) names the providers. Only the trip details are sent, never the user's name or email. Each plan is labelled as AI-researched estimates, not bookings.
> Install counting: the iPhone app includes Firebase Analytics without the advertising identifier (no AdSupport, no App Tracking Transparency prompt), only to count installs and app opens for our Google Ads measurement. No user data from the app is sent with it, and it does not track users across apps or websites.
> Exchange rates come from ExchangeRate-API (credited in the converter).
> Flight and hotel fares in a plan are AI estimates for the chosen dates; each has a link to check the live fare on Google Flights or Google Hotels.

- **Attachment:** none needed.

### Reply to the earlier rejection (Resolution Center)

If the rejected submission (guideline 3.1.1) is still open, reply there before you submit:

> Thank you for the review. My Holiday is now the free companion of nestiy.com (guideline 3.1.3(f)): the app has no in-app purchases and no prices, plans, memberships, or links or calls to action to buy anything. Accounts have usage limits set by the website; when one is reached, the app only says which limit was reached, with the plain-text line "Manage your account at nestiy.com" (not a link). The demo account is in the review notes.

### Version Release

Choose **"Manually release this version"**, so you pick the day once it's approved.

### Submit

**Add for Review** → **Submit to App Review**. Check the summary lists the build and **no**
In-App Purchases.

## 6. Things App Review checks (all done in the app)

| Guideline | How My Holiday meets it |
| --- | --- |
| 3.1.1 / 3.1.3(f) | No in-app purchases, prices, plans, memberships or links to buy; a reached limit only says which limit, plus the plain-text line "Manage your account at nestiy.com" (not a link) (`lib/widgets/limit_notice.dart`); `test/screens_test.dart` fails if a screen shows a sales word |
| 2.3.1 Hidden features | The review notes describe the account limits honestly |
| 2.1 Complete app | Demo account with a sample trip |
| 4.8 Sign in with Apple | Offered next to Google and email |
| 5.1.1(v) Account deletion | Profile → Delete account deletes the account and its data |
| 5.1.1 Purpose strings | Camera, Photos, "add to Photos" and Location texts say what they're for |
| 5.1.1 Privacy policy | nestiy.com/privacy-policy.html, sections 15 and 18 |
| 5.1.2(i) Data shared with AI | The terms accepted before the first plan and Privacy Policy section 15 name the AI providers; only trip details are sent |
| 2.3.3 Screenshots | Real iPhone screens of this version, none of prices or purchases |
