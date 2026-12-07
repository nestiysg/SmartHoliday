# Nestiy brand

## Character: Nestiy

All Nestiy products share one character, **Nestiy**: a glowing, egg-shaped peach body wearing a
matte salmon-coral house-roof hat with a blue chimney pipe, with dot eyes, a smile, rosy cheeks,
small arm nubs, stubby legs and iridescent butterfly wings on both sides. The official design is
`brand/nestiy-turnaround.jpg`.

**Never replace the official Nestiy logo** (the green house with the leaf) with the character.
App icons, splash screens, headers and other places for the logo keep the official logo as it is;
the character goes alongside it.

**Whenever you create or change graphics for any product** (icons, splash screens, illustrations,
empty states, onboarding, emails, marketing, store artwork), read `brand/NESTIY_CHARACTER.md` (in the `nestiysg/WebSite` repo) and
look at `design/brand/nestiy-turnaround.jpg` first, and use Nestiy as described there.

**My Holiday uses Eggi** (owner's decision, 23 Nov 2026): the egg-shaped white robot head with a black
screen face and glowing cyan eyes (WebSite repo `brand/eggi/`, see its README). This app's
`assets/nestiy/*.webp` (and `assets/nestiy/festival/`) are made from its official renders with
`python3 tools/make_nestiy.py ../WebSite/brand/eggi/png eggi`; add a pose there (and to `NestiyPose`).
The pose names in code stay the same. The Fairy renders (`brand/nestiy/3d/`) stay in the WebSite
repo. Don't redraw the character by hand.

**Exception, My Holiday app icon (owner's request, Oct 2026):** the My Holiday launcher icon is
the owner's own artwork (a suitcase, a plane and a globe on a soft sky-blue square,
`assets/icon/source/app_icon_original.jpg`), not the official logo. The splash screen and in-app
logo places still use the official logo.

# My Holiday app (repository SmartHoliday)

- **Glass theme** (owner, 7 Dec 2026; the Nestiy apps' benchmark from My Wallet, spec in
  nestiysg/mywallet `docs/glass-theme/README.md`): calm page `#F4F7F5` / `#141A18` with a faint mint
  glow (`GlassBackground`); glass cards in one plain colour (`#FBFCFB` / `#282E2B`) whose thickness is
  the `GlassRim` (a zero-size BoxBorder, `lib/app/theme.dart`; `AppCard` → `glassDecoration()`);
  **no shadows** except the glossy green's glow (`AppColors.selectedGloss` + `greenGlow`) on chosen
  items and main buttons; the floating frosted `GlassTabBar` with the rim (`lib/widgets/glass.dart`);
  list rows together in one glass card (radius 20, thin dividers). Draw glass on a Container or
  DecoratedBox, never an Ink. Final version: My Wallet build 38. Sheets and dialogs stay solid. Only the look changed: Eggi's artwork,
  the official logo and the app icon stay.
- People only ever see the character called **Nestiy**: design names (Eggi, Fairy, Green, White) only
  in code comments and asset folders.
- The app's name is **My Holiday** (owner's request, Oct 2026): use it in everything people see in
  the app. Its iPhone bundle ID is **`com.nestiy.myholiday`** (owner's request, 28 Nov 2026; it was
  `com.nestiy.smartholiday`). On **Android (Google Play) the package stays `com.nestiy.smartholiday`**
  (owner's decision, 28 Nov 2026: Play never lets a package name change); only the code namespace
  is `com.nestiy.myholiday`. The website client name stays `smart-holiday-app`
  (nestiy.com's `APP_CLIENTS` knows it).
- Same accounts and data as the website: the app only uses the WebSite repo's `api/` actions.
  Don't add app-only data on the server without a matching website change.
- Website changes start from the WebSite repo's `main` (the website team's latest release, v81 in
  Nov 2026) and take the next version number; never from an older `claude/*` release branch.
- The checklist must build exactly the website's items (tick keys are shared): keep
  `lib/checklist/checklist_builder.dart` in step with the website's `assets/js/travel-checklist.js`
  and keep `test/checklist_parity_test.dart` passing (README: "When the website's checklist changes").
- **Free companion of nestiy.com, no in-app purchases** (owner's decision, Nov 2026, like My Wallet;
  App Review 3.1.3(f)): nothing people see in the app or its store listing mentions Pro, plans,
  prices, memberships, upgrades or buying, and nothing links to buy on nestiy.com. A reached
  account limit shows only which limit (`lib/widgets/limit_notice.dart`), plus one plain-text line,
  exactly "Manage your account at nestiy.com" (`limitNoticeAccountLine`; owner's decision for every
  Nestiy app, 1 Dec 2026): never a link or button, and never the server's own message. Keep
  `expectNoSalesWords` in `test/screens_test.dart` passing. iPhone-only on iOS.
- TestFlight uploads only with the owner's permission, asked each time (owner's rule, Oct 2026).
  `.github/workflows/ios-testflight.yml` runs from the Actions tab or a pushed `testflight-*` tag,
  never on an ordinary push, so pushing code to a branch doesn't upload a build.
- **Firebase Analytics on iPhone only**, only so Google Ads can count installs (`first_open`; owner's
  decision, Dec 2026): FirebaseCore + FirebaseAnalyticsCore 12.x (no advertising ID, no tracking
  prompt; Firebase 13 clashes with Google Sign-In 8) in the iOS project, `FirebaseApp.configure()`
  in `AppDelegate.swift`, `ios/Runner/GoogleService-Info.plist` (Firebase project nestiy-6a9d7). Ad
  personalisation signals and automatic screen reporting are off. No Firebase on Android, and no
  other Firebase parts. Privacy Policy section 18 (website v146) describes it.
- Screens get trips only through `TripRepository` (`lib/offline/`), so the offline / online switch
  keeps working for every feature.
