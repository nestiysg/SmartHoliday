# Smart Holiday (iPhone and Android)

The Nestiy **Smart Holiday** app: AI trip plans, a travel checklist and a Travel Bag for every
trip, with Nestiy as the guide. It uses the **same accounts, trips, checklists, Travel Bags and
plan limits as Smart Holiday on the website** (www.nestiy.com/smart-holiday.html): it talks to the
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
  "Nestiy is planning" runs the website's three planning steps and saves the trip in My trips.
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

1. **Website**: release 60 or later (the Travel Bag from 58, the app's sign-in from 59, editing the
   plan and removing checklist items from 60, WebSite branch `claude/smart-holiday-edits-v60`). The
   app uses only the website's own actions.
2. **App sign-in token**: the app sends `X-Nestiy-Client: smart-holiday-app`; the website gives it
   a sign-in token from release 59 (WebSite branch `claude/smart-holiday-app-v59`).
3. **Bundle ID**: `com.nestiy.smartholiday` on both platforms. It must be in `apple_client_ids` in
   the website's live `api/config.php` for Sign in with Apple (release 59 explains the line).
4. **Sign in with Google**: use the **same Google Cloud project and the same website (Web) client
   ID** as the website and Smart Office: the app asks the website for it, and Google's sign-in
   token is addressed to it, which is what keeps the accounts shared. Google ties each phone
   client to one app ID, so add two new clients to that project (Smart Office's are for
   `com.nestiy.smartoffice` and can't be reused):
   - **iOS**: done. The iOS client for `com.nestiy.smartholiday` is in `ios/Runner/Info.plist`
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

## Look and feel

The design in `design/` (brief, mockups for both themes, and `design/app-screens/` with pictures of
the real screens): "Nestiy sky" by day and "Nestiy twilight" at night, white rounded cards, coral
buttons, Nunito, and **Nestiy**: the official 3D renders (WebSite repo `brand/nestiy/3d/`), made into
`assets/nestiy/*.webp` (and the festival looks in `assets/nestiy/festival/`) by
`python3 tools/make_nestiy.py ../WebSite/brand/nestiy/3d`.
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
