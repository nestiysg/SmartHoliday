# Nestiy brand

## Character: Nestiy

All Nestiy products share one character, **Nestiy**: a glowing, egg-shaped peach body wearing a
matte salmon-coral house-roof hat with a blue chimney pipe, with dot eyes, a smile, rosy cheeks,
small arm nubs, stubby legs and iridescent butterfly wings on both sides. The official design is
`brand/nestiy-turnaround.jpg`.

> **Green (November 2026):** Nestiy also has a character called **Green**, a glossy 3D white house robot with a green roof, a black screen face and glowing cyan eyes (`design/brand/green/`, see its README). Fairy and Green (and White, where added) all stay. Each product team chooses which one to use for future deployments; until this product's team decides, keep using the character it already shows. Never delete any character's files.

**Never replace the official Nestiy logo** (the green house with the leaf) with the character.
App icons, splash screens, headers and other places for the logo keep the official logo as it is;
the character goes alongside it.

**Whenever you create or change graphics for any product** (icons, splash screens, illustrations,
empty states, onboarding, emails, marketing, store artwork), read `brand/NESTIY_CHARACTER.md` (in the `nestiysg/WebSite` repo) and
look at `design/brand/nestiy-turnaround.jpg` first, and use Nestiy as described there.

For the AI assistant and any new artwork, use the **official 3D renders** in the WebSite repo's
`brand/nestiy/3d/` (October 2026). This app's `assets/nestiy/*.webp` are made from them with
`python3 tools/make_nestiy.py ../WebSite/brand/nestiy/3d`; add a pose there (and to `NestiyPose`).
Don't redraw the character by hand.

**Exception, Smart Holiday app icon (owner's request, Oct 2026):** the Smart Holiday launcher icon is
the owner's own artwork (a suitcase, a plane and a globe on a soft sky-blue square,
`assets/icon/source/app_icon_original.jpg`), not the official logo. The splash screen and in-app
logo places still use the official logo.

# Smart Holiday app (shown to people as "My Holiday")

- The app's name is **My Holiday** (owner's request, Oct 2026): use it in everything people see in
  the app. Keep the identifiers (`com.nestiy.smartholiday`, `smart-holiday-app`).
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
  account limit shows only which limit (`lib/widgets/limit_notice.dart`). Keep
  `expectNoSalesWords` in `test/screens_test.dart` passing. iPhone-only on iOS.
- TestFlight uploads only with the owner's permission, asked each time (owner's rule, Oct 2026).
  `.github/workflows/ios-testflight.yml` runs from the Actions tab or a pushed `testflight-*` tag,
  never on an ordinary push, so pushing code to a branch doesn't upload a build.
- Screens get trips only through `TripRepository` (`lib/offline/`), so the offline / online switch
  keeps working for every feature.
