# My Holiday (iPhone and Android)

**Name:** the app is called **My Holiday** (renamed from Smart Holiday in Oct 2026). Its iPhone
bundle ID is `com.nestiy.myholiday` (owner's request, 28 Nov 2026; before that
`com.nestiy.smartholiday`, which only TestFlight builds used). On Android the Google Play package
stays `com.nestiy.smartholiday` (Play never lets it change); the code namespace is
`com.nestiy.myholiday`. The website client name
`smart-holiday-app` and this repository's name stay as they were. On the website the planner is
called My Holiday too.

The Nestiy **My Holiday** app: AI trip plans, a travel checklist and a Travel Bag for every
trip, with Nestiy (Eggi) as the guide. It uses the **same accounts, trips, checklists, Travel Bags and
plan limits as My Holiday on the website** (www.nestiy.com/smart-holiday.html): it talks to the
website's PHP API in `nestiysg/WebSite` → `api/` (`auth.php`, `holiday.php`, `bag.php`), like the
Smart Office app does. Work started in the app continues on the website and the other way round.

Built with Flutter, the same stack and structure as the Smart Office app (`nestiysg/SmartOffice`).

## What it does

- **Sign in / create account** with email and password, Google, or Apple (iPhone): the same
  Nestiy account as the website and Smart Office.
- **Explore**: the next trip with an "in 19 days" calendar, "plan a whole trip in one sentence"
  and trip ideas. Around a festival (Christmas, Lunar New Year, Hari Raya, Deepavali, Vesak,
  Mid-Autumn, Good Friday, Easter, Holi, Thanksgiving, New Year, National Day) Nestiy wears the
  festival look and greets you, as on the website's home page: the public holidays of the account's
  country (else the phone's region, else Singapore) from `calendar.php?action=holidays`, kept for a
  week (`lib/festival/festival.dart`, a port of the website's `assets/js/nestiy-seasons.js`).
  Preview a look with `flutter run --dart-define=NESTIY_LOOK=deepavali`.
- **Plan a trip**: the website's form (destinations, budget and currency, exact dates or a number
  of days, travel style, adults, children and their ages, travelling from and nationality chosen
  from the country list, terms).
  "Nestiy is planning": the website makes the plan by itself (website 80: step 1, then steps 2
  and 3 at the same time) and saves it in My trips. The person can leave the screen or the app:
  `PlanWatcher` (`lib/services/plan_watcher.dart`) follows the plan (a banner on every tab), runs
  the steps from the app only if the website can't, and when the app is in the background a
  background download of `holiday.php?action=wait` (background_downloader) shows "Your trip is
  ready" as a notification. Older websites: the app runs the three steps itself, as before.
- **Trip theme** (Family with kids, Bachelor, Solo, Adventure, Playful, Scenery, Hiking, Culture,
  Relax; `lib/trips/trip_theme.dart`), or **your own words** ("street food and night markets",
  up to 80 characters; website 112, designed with Gemini): chosen on the plan form ("Your own"), and
  on top of a trip's itinerary ("Your own…").
  Choosing another theme for a saved trip asks first, then Nestiy plans its days, places nearby
  and food again for it (`holiday.php?action=retheme`, website 90); dates, cities, flights,
  hotels, costs and each day's stay and documents stay. Needs internet; offline trips keep the
  new plan on the phone.
- **Nestiy's shot** (on each day card and day page; `lib/modules/trips/shots_page.dart`): the
  day's popular photo spots and how to take the shot (when, where to stand, angle, pose, tip),
  each with an **original Nestiy picture** drawn by Gemini for the guide from that text and the
  official Nestiy artwork; no one's photo is copied or edited. "See people's photos" opens a web
  search; "Get there" routes to the spot. From `holiday.php?action=shots` (website 89), kept with
  the day (and on the phone for offline trips) and removed by the website after 6 months.
- **Today's exchange rate** on top of a trip (`lib/widgets/fx_strip.dart`): the account's home
  currency against the trip's currencies (`holiday.php?action=fx`, website 89, ExchangeRate-API),
  with a converter; the last rates stay on the phone for offline use.
- **A day of the trip** (Days tab → a day): its plan, **tonight's stay** (a suggested hotel of the
  trip, home or another place; "Way back to your stay" opens Get there to it) and the **day's
  tickets and documents**, picked from the Travel Bag or added new (they go in the Travel Bag and
  on the day). Saved in the trip's plan (`itinerary[].stay`, `itinerary[].docs`) through
  `holiday.php?action=day_info` (website 88), so nestiy.com shows them; offline trips keep them
  on the phone and send them later (`TripRepository.setDayInfo`). Day cards show both at a glance.
- **Get there** (a trip's page, and under its hotels, places and events): pick a place of the
  trip or search one, and see walking, public transport and taxi from where the phone is, each
  with an estimated time and fare, then open Google Maps for directions (it starts from the
  phone's location). Distances are worked out on the phone (`lib/getthere/`); the location is
  never sent. Each city's usual fares come from the website (`holiday.php?action=fares`,
  website 85) and are kept on the phone for 30 days, so they work offline.
- **My trips** and **a trip's page**: overview, day-by-day, flights, hotels, visa and entry rules,
  costs, transport and food, budget status, "I went", delete, open on nestiy.com. Flights and
  hotels say on which day the prices were searched (the estimates are as of then) and have the
  website's "Check live price on Google Flights / Google Hotels" links (opened in the browser).
  Every price is shown as a range at most 20% wide (`priceBand()` in `lib/trips/models.dart`, the
  same rule as the website's `holiday_band()`), with the typical price next to it.
- **Download PDF** (the PDF button at the top of a trip): the website's designed PDF of the plan
  (`lib/trips/trip_pdf.dart`, a port of the website's `assets/js/holiday-pdf.js`), made on the
  phone from the trip as it is now (renamed and updated days, checklist ticks), also offline; the
  share sheet saves, prints or sends it.
- **Edit the plan** (as on the website): a pencil by the trip's title renames it; a pencil by every
  day's title changes it, and the day then shows **Update trip**: Nestiy rewrites that day for the
  new title (`holiday.php` `edit` / `update_day`). Renames and new titles work offline too; Update
  trip needs internet.
- **Travel checklist**: exactly the website's items (same keys, so ticks show on both), plugs and
  voltage, weather, per-traveller items, your own items, "Buy" links to local online stores.
  Any item can be removed (×; the app asks first); removed items are saved with the trip, so they are gone
  on the website too, and "Bring back N removed items" returns them.
- **Travel Bag** for each trip: groups (one per traveller, or "Shared") holding PDFs, photos,
  links and notes; search; rename, move and delete; **scan with the camera** (app only); big
  photos are made smaller first; storage shared with Smart Office, as on the website.
- **My travel globe**: the website's cartoon 3D globe (`lib/globe/`, a port of the website's
  `assets/js/travel-map.js`): real countries (Natural Earth, `assets/data/world.json` from
  `python3 tools/make_world.py ../WebSite/assets/data/countries-110m.json`), visited ones in yellow
  and planned ones in mint, landmark badges, flight arcs from home, clouds; it turns slowly and
  spins with a finger. **Share my globe** makes the same 1200 × 630 picture as the website and
  gets its public link from `holiday.php` `share_map`, then offers the website's share buttons:
  WhatsApp, Facebook, Instagram, X, LinkedIn, Telegram, Email, More apps, Save picture, Copy link
  and Stop sharing (`unshare_map`). Facebook and LinkedIn open their share pages in a browser view
  inside the app (as the website does; their apps would drop the post), X and Telegram use their
  apps' compose links (else the share page), and Instagram, which takes no text from other apps,
  gets the picture with the caption copied for pasting.
- **Profile**: plan, sync status, trips kept on the phone and the space they use, Light / Dark /
  Auto theme, sign out, delete account.

### Offline or online, per trip

At the top of every trip (on its card in My trips, and on the trip's page) is a switch:

- **Online** (the default): the trip lives on the Nestiy website; the phone keeps nothing.
  Opening it needs internet.
- **Available offline**: everything is downloaded to the phone (the plan, the checklist, the
  Travel Bag and every PDF and photo in it), so the trip works with no internet: read the plan,
  tick the checklist, open documents, add notes, links, photos and scans, rename or move things.
  The trip is still saved on the website too. Changes made without internet wait in an outbox and
  are sent as soon as the phone is online (things made and removed offline are never sent);
  changes made on the website are picked up when the trip is opened online.
- Switching back to **Online** sends anything still waiting, then deletes the phone's copy and
  gives the space back. If there are unsent changes and no internet, the app keeps the copy and
  says so, so nothing is lost.

The phone's copies live in the app's private storage (`<app support>/offline-trips/`, see
`lib/offline/offline_store.dart`) and are **encrypted** (AES-256-GCM, `lib/offline/vault.dart`):
the plan, checklist, Travel Bag documents (passport scans, tickets…) and the outbox. The key is
made on the phone and kept in the iPhone Keychain / Android Keystore-backed storage, "this device
only", so a phone backup holds only unreadable files. Photos are decrypted in memory to be shown;
a PDF opened in another app (or shared) gets a short-lived plain copy in the app's cache, removed
whenever the app starts or comes back to the front. Signing out (or another account signing in)
removes everything.

## Before the first release

1. **Website**: release 82 or later (the Travel Bag from 58, the app's sign-in from 59, editing the
   plan and removing checklist items from 60, plans that finish in the background from 80, and
   Privacy Policy section 18 for an app without payments from 82: WebSite branch
   `claude/my-holiday-v82`, built on the website team's v81 in `main`). The app uses only the website's own actions.
2. **App sign-in token**: the app sends `X-Nestiy-Client: smart-holiday-app`; the website gives it
   a sign-in token from release 59 (WebSite branch `claude/smart-holiday-app-v59`).
3. **Bundle ID**: `com.nestiy.myholiday` on iPhone, `com.nestiy.smartholiday` on Android (Play). It must be in `apple_client_ids` in
   the website's live `api/config.php` for Sign in with Apple (release 59 explains the line).
4. **Sign in with Google**: use the **same Google Cloud project and the same website (Web) client
   ID** as the website and Smart Office: the app asks the website for it, and Google's sign-in
   token is addressed to it, which is what keeps the accounts shared. Google ties each phone
   client to one app ID, so add two new clients to that project (Smart Office's are for
   `com.nestiy.smartoffice` and can't be reused):
   - **iOS**: done. The iOS client for `com.nestiy.myholiday` is in `ios/Runner/Info.plist`
     (`GIDClientID` and its reversed form in `CFBundleURLSchemes`) and `AppConfig.googleIosClientId`;
     change all three together;
   - **Android**: done. The Android client is
     `599386397163-36d86qcctqmk8e4abeqg157kjh08ub76.apps.googleusercontent.com`. The app never sends
     it: Google recognises the app by its package name and signing key, so that client must list
     the SHA-1 of every key that signs the app (the upload key and Google Play's app signing key,
     plus your debug key for testing). Add another Android client in the same project for each
     extra key if needed.
5. **Sign in with Apple**: enable it for the bundle ID in Apple Developer > Identifiers (the
   entitlement file is already set up).
6. **Android signing**: create `android/key.properties` (not committed) and a release signing
   config, as in the Smart Office app.
7. **Store listings** need the privacy policy URL and must say accounts can be deleted in the app
   (Profile > Delete account).

## Free companion of nestiy.com (no in-app purchases)

My Holiday is the free companion of nestiy.com (App Review guideline 3.1.3(f)), like My Wallet:
the app has **no in-app purchases** and never mentions plans, prices, memberships, upgrades or
buying, nor links to buy anything on the website. Memberships are bought only on nestiy.com;
Pro bought anywhere applies to the account, so it works in the app too.

- Accounts still have limits (AI trip plans per month, storage), set and enforced by the website.
  Nothing about them shows until one is reached. Then the website answers `code: plan_limit`,
  and the app shows only which limit was reached, plus the plain-text line "Manage your account at nestiy.com" (not a link) (`lib/widgets/limit_notice.dart`); the
  server's message, which names plans, is never shown (`ApiClient` replaces it).
- The Travel Bag shows only the space used, not the limit.
- `test/screens_test.dart` checks every screen it shows for sales words (`salesWords`), and
  `test/limit_notice_test.dart` checks the notices. Keep both passing when adding screens.
- The app is **iPhone-only** on iOS (`TARGETED_DEVICE_FAMILY = 1`): no iPad layout or iPad
  screenshots to review.

## App Store submission

`store/APP_STORE_LISTING.md` has every App Store Connect step and answer (free companion app, no
in-app purchases). Screenshots are the real screens with sample data
(`test/store_screenshots_test.dart` → `store/raw/`), framed with captions and Nestiy by
`store/frame.py` → `store/appstore/{iphone,iphone-large}/`.

## TestFlight builds

`.github/workflows/ios-testflight.yml` builds the app on a GitHub Mac and uploads it to TestFlight,
the same way as the Smart Office and main Nestiy apps. It uploads **only with the owner's approval
each time**: from Actions > iOS TestFlight > Run workflow, or by pushing a `testflight-*` tag
(e.g. `git tag testflight-109 && git push origin testflight-109`). An ordinary push uploads nothing. It signs with the Apple
Distribution certificate and an App Store provisioning profile for `com.nestiy.myholiday`
(manual signing, only on the GitHub Mac) and uploads with the App Store Connect API key. Build
number: 100 + the run number, so every upload is higher than the last.

Repository secrets (Settings > Secrets and variables > Actions), the same as the other apps except
the profile: `APPLE_CERTIFICATE_P12_BASE64`, `APPLE_CERTIFICATE_PASSWORD`,
`APPLE_PROVISIONING_PROFILE_BASE64` (an **App Store** profile for `com.nestiy.myholiday`, base64:
`base64 -i file.mobileprovision | pbcopy`), `APP_STORE_CONNECT_KEY_ID`,
`APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_KEY_P8`. If one is missing, the run stops at its
first step and names it.

Or, on a Mac: `flutter build ipa`, then upload `build/ios/ipa/*.ipa` with Transporter.

## Google Play (Android app bundle)

`.github/workflows/android-release.yml` builds a signed `.aab` on GitHub (Actions > Android release
(.aab) > Run workflow, or an `android-*` tag). It publishes nothing: download the **my-holiday-aab**
artifact from the run and upload it in Google Play Console. Version code = 100 + the run number.

- **Upload key:** repository secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`,
  `ANDROID_KEY_ALIAS`. The first run without them makes a new upload key and attaches it as
  **upload-key-SAVE-THIS** (kept 7 days): keep it safe and add the three secrets from it, as Google
  Play only takes bundles signed with the key of the first upload. Use Play App Signing (the default).
- **Google sign-in on Android:** add the SHA-1 of the upload key (in the run summary) and of Play's
  app signing key (Play Console > Test and release > App integrity) to the Android OAuth client in
  Google Cloud (package `com.nestiy.smartholiday`).
- The same free-companion rule applies to the Play listing: no prices, plans or buying.

## Look and feel

The **My Wallet** theme shared by the Nestiy apps (`nestiysg/MyWallet`, `lib/theme/app_theme.dart`):
Manrope, Nestiy green buttons and selections on an off-white page, white cards with hairline borders,
green-tinted charcoal in dark mode, tab headers with the official logo in a soft green tile, and a
green greeting card with Nestiy on Explore (`lib/app/theme.dart`, `TabHeader` in
`lib/widgets/common.dart`). Pictures of the real screens in both themes: `design/app-screens/`.
**Nestiy**: My Holiday shows **Eggi** (owner's decision, 23 Nov 2026), from its official renders
(WebSite repo `brand/eggi/png/`), made into `assets/nestiy/*.webp` (and the festival looks in
`assets/nestiy/festival/`) by `python3 tools/make_nestiy.py ../WebSite/brand/eggi/png eggi`.
The **app icon** is the owner's artwork (a suitcase, a plane and a globe on a soft sky-blue square,
`assets/icon/source/app_icon_original.jpg`; `python3 tools/make_icon.py`, then
`dart run flutter_launcher_icons`). The splash screen (white in light and dark mode,
`flutter_native_splash.yaml`, then `dart run flutter_native_splash:create`) and the sign-in header
use the **official Nestiy logo**, unchanged.

## Develop

```sh
flutter pub get
flutter run                                                    # uses https://www.nestiy.com
flutter run --dart-define=NESTIY_SITE=http://10.0.2.2:8099      # a local copy of the website (Android emulator)
```

Tests:

```sh
flutter analyze
flutter test                                                   # checklist parity, offline / online, screens
flutter test test/screens_test.dart --update-goldens --dart-define=SCREENSHOTS=../design/app-screens   # pictures of every screen
```

When the website's checklist changes (`assets/js/travel-checklist.js`):

```sh
node tools/gen_checklist_data.js ../WebSite/assets/js/travel-checklist.js           # the knowledge tables
node tools/gen_checklist_fixture.js ../WebSite/assets/js/travel-checklist.js ../WebSite/assets/data/holiday-example.json
flutter test test/checklist_parity_test.dart                    # then port any logic change until it passes
```

## Code map

| Folder | What is in it |
| --- | --- |
| `lib/api`, `lib/services` | API client (token sign-in, uploads, streamed plan steps), account, `holiday.php` and `bag.php` |
| `lib/offline` | The phone's copies of offline trips, the outbox of offline changes, and `TripRepository`, where every screen gets its trips from |
| `lib/checklist` | The travel checklist, ported from the website (`checklist_data.dart` is generated) |
| `lib/trips` | Trips, plans and Travel Bags as the website sends them |
| `lib/modules` | Screens: sign-in, Explore, My trips, a trip, plan a trip, checklist, Travel Bag, globe, profile |
