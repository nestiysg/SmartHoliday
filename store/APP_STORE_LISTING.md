# My Holiday by Nestiy: App Store submission with In-App Purchase

Everything to do and paste in App Store Connect, in order. Bundle ID `com.nestiy.smartholiday`,
version 1.0.0. The app was rejected under guideline 3.1.1 because Pro could only be bought on the
website; Pro is now sold in the app with In-App Purchase, as Apple asked.

## 0. Before you start (do these first)

- [ ] **Website release 80 is live** (WebSite branch `claude/my-holiday-v80`, built on the
      website team's v79 in `main`). v79 already accepts My Holiday's App Store purchases; v80
      adds Privacy Policy section 18 "My Holiday" and trip plans that finish in the background.
      Merging the branch into `main` puts it on nestiy.com (the deploy backs up first and never
      touches `api/config.php`, `api/bag/` or `api/uploads/`); or upload the v80 zip by hand.
      Check Admin shows version 80. **Don't use the older branches** `claude/smart-holiday-iap-v61`,
      `claude/my-holiday-iap-v73` or `claude/my-holiday-background-v74`: they were made before
      the website team's v73–v79 and would undo them.
- [ ] **Paid Apps Agreement is Active**: App Store Connect → Business (or Agreements, Tax, and
      Banking) → Paid Apps → status *Active*, with bank and tax forms filled in. Without it the
      products don't load in the app, App Review sees "The plans aren't available" and rejects
      the app again.
- [ ] **Newest TestFlight build** (108 or later): it sends purchases to the website's
      `apple_verify` (website 79+) and notifies the person when a trip plan is ready. Older builds use the v61 address, which the live
      website doesn't have.
- [ ] **Demo account for App Review** on nestiy.com, on the **Free** plan, e.g.
      `appreview@nestiy.com` with a strong password. Sign in on nestiy.com, make one trip plan
      (e.g. "Japan for 2, SGD 6,000, 7 days"), and add one PDF or photo to its Travel Bag. Then sign
      in to it once on the TestFlight build to check. (The reviewer buys Pro with a Sandbox
      account, so this account gets real Pro time; that's fine.)
- [ ] **Try a purchase yourself on TestFlight** (TestFlight purchases are free Sandbox purchases):
      Profile → Get Pro → 1 month. Your plan should show Pro, and Admin → Payments should list
      "App Store Sandbox".

## 1. Create the two In-App Purchases

App Store Connect → Apps → My Holiday → **Monetization → In-App Purchases** → **+**.

> Choose **Non-Renewing Subscription**. Don't use the "Subscriptions" page: that one is for
> auto-renewable subscriptions. Pro on nestiy.com is bought for a fixed time and never renews by
> itself, and the app sells it the same way (same as the Smart Office app).

Make two, with exactly these product IDs (the app and the website look for them):

| Field | Product 1 | Product 2 |
| --- | --- | --- |
| Type | Non-Renewing Subscription | Non-Renewing Subscription |
| Reference Name (only you see it) | `Pro 1 month` | `Pro 12 months` |
| Product ID | `com.nestiy.smartholiday.pro.1month` | `com.nestiy.smartholiday.pro.12months` |

For each one, open it and fill in:

**Availability:** all countries and regions (or the same as the app).

**Price Schedule → Add Pricing:** base country **Singapore (SGD)**, then let Apple set the other
countries from it.

| Product | Price |
| --- | --- |
| Pro 1 month | **SGD 9.98** |
| Pro 12 months | **SGD 99.98** (the app shows "Save 17%" and S$8.33 a month) |

**App Store Localization → English (U.S.)** (add English (U.K.) and English (Australia) too if you
like, with the same text):

| Field | Pro 1 month | Pro 12 months |
| --- | --- | --- |
| Display Name (35 max) | `Pro for 1 month` | `Pro for 12 months` |
| Description (55 max) | `Unlimited AI trip plans and 1 GB. Doesn't renew.` | `A year of unlimited AI trip plans. Doesn't renew.` |

**Review Information:**

- Screenshot: `store/appstore/iap-review-screenshot.png` (the Get Pro screen, 1320 × 2868).
- Review Notes (paste):

> Nestiy Pro for a fixed time (1 or 12 months). It never renews by itself. Buying it adds the months to the user's Nestiy account, so Pro also works on nestiy.com and in our Smart Office app (which sells the same plan). To buy in the app: Profile → Get Pro (or Plan → "Get Pro" when the free AI plans are used up). Restore purchases is on the same screen. Demo account in the app's review notes.

**Tax category:** leave the default (App Store software).

Each product should now say **Ready to Submit**. New In-App Purchases are reviewed together with
an app version (step 6).

**App Store Server Notifications** (so refunds take the Pro time off again): Apps → My Holiday →
**General → App Information** → App Store Server Notifications → set both Production and Sandbox
Server URL to
`https://www.nestiy.com/api/billing.php?action=apple_notify` (Version 2 notifications).

## 2. App Information (General → App Information)

| Field | Value |
| --- | --- |
| Name (30 max) | `My Holiday by Nestiy` (if "My Holiday" alone is free, you can use it; App Store names must be unique) |
| Subtitle (30 max) | `AI trip planner & checklist` |
| Primary category | Travel |
| Secondary category | Productivity |
| Content rights | "No, it does not contain, show, or access third-party content" (the plans are written for the user; links open the airline, hotel or Google page in a browser) |
| Age rating | 4+ (answers in section 4) |

## 3. Pricing and Availability

- App price: **Free** (USD 0). Pro is the In-App Purchase.
- Availability: all countries and regions (or the ones you want).
- iPhone and iPad apps on Apple silicon Macs: "Make available" is fine.

## 4. Age Rating (App Information → Age Rating → Edit)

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

## 5. App Privacy (left menu → App Privacy)

- **Privacy Policy URL:** `https://www.nestiy.com/privacy-policy.html` (sections 15 and 18, website v80)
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
| Purchases | Purchase History | The Pro purchase record Apple signs (product, date, price) kept with the account |
| Identifiers | User ID | The Nestiy account ID |

Don't choose: Location (the app never reads the phone's location; "travelling from" is typed or
picked by the user), Contacts, Health, Financial Info (Apple handles the payment; we never see
card details), Browsing or Search History, Usage Data, Diagnostics, Device ID, Advertising Data,
Sensitive Info.

**Tracking:** No (no ads, no analytics or tracking tools, no data brokers).

## 6. Version page (1.0 Prepare for Submission)

### Screenshots

Upload in order, 01 to 10. They're the real app screens with sample data
(`test/store_screenshots_test.dart`, framed by `store/frame.py`).

| Tab in App Store Connect | Folder | Size | |
| --- | --- | --- | --- |
| iPhone 6.9" (or "iPhone with Dynamic Island, large") | `store/appstore/iphone-large/` | 1320 × 2868 | required |
| iPhone 6.3" (or "iPhone with Dynamic Island, medium") | `store/appstore/iphone/` | 1206 × 2622 | optional (App Store Connect can scale the 6.9" ones) |
| iPad 13" | `store/appstore/ipad/` | 2064 × 2752 | required, because the app runs on iPad |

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
| 09 | Plan more with Pro |
| 10 | Light and dark themes |

To make them again after the app changes:

```bash
flutter test test/store_screenshots_test.dart --update-goldens --dart-define=STORE_SHOTS=../store/raw
python3 store/frame.py
```

The App Store icon comes from the build; `store/appstore/app-icon-1024.png` is a copy if a form
asks for it.

### Promotional text (170 max)

Tell Nestiy where you want to go and get a whole trip: days, flights, hotels and costs. Keep tickets in your Travel Bag and take it all with you, even offline.

### Description (4000 max)

My Holiday plans your whole trip from one sentence, with Nestiy, your friendly travel helper, by your side.

PLAN A WHOLE TRIP IN ONE SENTENCE
• Say where, when, who's going and your budget, like "Japan for 2, SGD 6,000, 7 days"
• Get a day-by-day plan with morning, afternoon and evening ideas, tips and popular places nearby
• See the likely total and whether it fits your budget, shown as a price range
• Rename a day or change it, then update the plan in one tap

FLIGHTS AND HOTELS, PRICED
• Suggested flights and hotels with typical prices for your dates
• Links to check today's live prices on Google Flights and Google Hotels
• Visa notes for your nationality and the season's festivals

A CHECKLIST MADE FOR YOUR TRIP
• Documents, money, packing, electronics and more, made for where and when you travel
• Tick items as you go, add your own, remove what you don't need

YOUR TRAVEL BAG
• Keep e-tickets, bookings, passport copies and links together for each trip
• Scan with the camera or add a PDF or photo
• Only you can see it

EVERY TRIP, EVEN OFFLINE
• Turn a trip offline to keep its plan, checklist and Travel Bag on your phone, encrypted
• Changes you make offline are sent when you're back online

YOUR TRAVEL GLOBE
• Every trip pinned on a 3D globe, with countries visited and planned
• Share it to WhatsApp, Instagram, Facebook, X, LinkedIn, Telegram or email

ONE ACCOUNT, EVERYWHERE
• Sign in with Apple, Google or email
• Your trips sync with nestiy.com: start a trip here, finish it on the web
• Download any plan as a PDF
• Light and dark themes, no ads, no tracking

NESTIY PRO
• Free: 2 AI trip plans a month and 10 MB for your Travel Bag
• Pro: unlimited AI trip plans and 1 GB of storage, on the app, nestiy.com and Smart Office
• Pro for 1 month or 12 months, bought in the app. It never renews by itself.

Terms of Use: https://www.nestiy.com/terms.html
Privacy Policy: https://www.nestiy.com/privacy-policy.html

Questions or ideas? Write to hello@nestiy.com. We'd love to hear from you.

### Keywords (100 max, comma separated, no spaces)

trip,planner,travel,itinerary,vacation,AI,packing,checklist,flights,hotels,offline,globe,budget

### URLs and copyright

| Field | Value |
| --- | --- |
| Support URL | `https://www.nestiy.com` |
| Marketing URL (optional) | `https://www.nestiy.com/smart-holiday.html` |
| Copyright | `2026 Nestiy` |

### What's New

Leave empty for version 1.0.0.

### Build

Build → **+** → the newest TestFlight build (108 or later). Export compliance isn't asked:
`ITSAppUsesNonExemptEncryption` is `NO` in the app (it uses the HTTPS built into iOS, and its
offline encryption only protects the user's own trips on the phone, which is exempt).

### In-App Purchases and Subscriptions

On the version page, find **In-App Purchases and Subscriptions** → **Select In-App Purchases** →
tick **Pro 1 month** and **Pro 12 months** → Done. They're reviewed with this version (the
first In-App Purchases must go with an app version).

### App Review Information

- **Sign-in required:** Yes
- **User name / Password:** the demo account from step 0.
- **Contact information:** your first and last name, phone number and email.
- **Notes** (paste):

> My Holiday is the trip planner app for nestiy.com (Smart Holiday on the website). The demo account above has a sample trip with a plan and a Travel Bag document.
>
> In-App Purchase (guideline 3.1.1): Nestiy Pro is now sold in the app with In-App Purchase. Profile → "Get Pro" shows the two products: Pro for 1 month (com.nestiy.smartholiday.pro.1month) and Pro for 12 months (com.nestiy.smartholiday.pro.12months). They are Non-Renewing Subscriptions: a fixed time of Pro that never renews by itself, the same as the plans on our website. The screen shows the price, length and "doesn't renew", plus Restore purchases, Terms of Use and Privacy Policy. After a purchase, our server checks Apple's signed transaction and adds the months to the user's Nestiy account, so Pro also works on nestiy.com and in our Smart Office app. The app has no links to buy elsewhere.
>
> Sign in with Apple, Google and email are on the sign-in screen. To delete an account: Profile → Delete account.
> The camera is used only to scan tickets or passports into the Travel Bag; Photos access is used to add a photo, and to save the travel globe picture when sharing to Instagram.
> Notifications: only "Your trip is ready" when a trip plan finishes while the app is in the background (no marketing, no push server).
> Flight and hotel prices in a plan are AI estimates for the chosen dates; each has a link to check the live price on Google Flights or Google Hotels.

- **Attachment:** none needed.

### Reply to the earlier rejection (Resolution Center)

If the rejected submission is still open, reply there before you submit (App Store Connect →
the app → App Review → the message from Apple):

> Thank you for the review. Nestiy Pro is now sold in the app with In-App Purchase (two Non-Renewing Subscriptions, Pro for 1 month and Pro for 12 months, submitted with this build). They are on Profile → Get Pro, with Restore purchases. The app no longer refers to buying Pro anywhere else. The demo account is in the review notes.

### Version Release

Your choice: "Manually release this version" lets you pick the day; "Automatically release"
publishes as soon as it's approved.

### Submit

**Add for Review** → **Submit to App Review**. Check the summary lists the build and both
In-App Purchases.

## 7. Things App Review checks for In-App Purchase (all done in the app)

| Guideline | How My Holiday meets it |
| --- | --- |
| 3.1.1 In-App Purchase | Pro is sold only with In-App Purchase in the iOS app; no links or buttons to buy on the web |
| 3.1.1 Restore | "Restore purchases" on the Get Pro screen; Pro is also kept on the Nestiy account on every device |
| 3.1.2 Clear terms | Each plan shows its price, length and "doesn't renew"; payment text, Terms of Use and Privacy Policy links under the plans |
| 3.1.3(b) Multiplatform | Pro bought in the app also works on nestiy.com and in Smart Office, and is also sold in the app |
| 2.1 Complete app | Demo account with a sample trip; products load once the Paid Apps Agreement is active |
| 4.8 Sign in with Apple | Offered next to Google and email |
| 5.1.1(v) Account deletion | Profile → Delete account deletes the account and its data |
| 5.1.1 Purpose strings | Camera, Photos and "add to Photos" texts say what they're for |
| 5.1.1 Privacy policy | nestiy.com/privacy-policy.html, sections 15 and 18 (website v80) |
| 2.3.3 Screenshots | Real app screens of this version |

## If App Review says the products didn't load

1. Paid Apps Agreement is Active (step 0).
2. Both products say "Ready to Submit" or "Waiting for Review", with prices, a localization and a
   review screenshot.
3. Both product IDs are exactly as in step 1.
4. Both are ticked under In-App Purchases and Subscriptions on the version page.
