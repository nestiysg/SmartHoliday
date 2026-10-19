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

For the AI assistant and any new artwork, use the vector poses in the WebSite repo's `brand/nestiy/`
(`svg/` sources, `png/` renders; this app's `assets/nestiy/` are 640 px renders of them). Add new poses through `brand/nestiy/gen.py`, so Nestiy stays
on-model; don't redraw the character by hand.

**Exception, Smart Holiday app icon (owner's request, Oct 2026):** the Smart Holiday launcher icon is
the owner's own artwork (a suitcase and a palm tree on a soft blue-to-pink square,
`assets/icon/source/app_icon_original.jpg`), not the official logo. The splash screen and in-app
logo places still use the official logo.

# Smart Holiday app

- Same accounts and data as the website: the app only uses the WebSite repo's `api/` actions.
  Don't add app-only data on the server without a matching website change.
- The checklist must build exactly the website's items (tick keys are shared): keep
  `lib/checklist/checklist_builder.dart` in step with the website's `assets/js/travel-checklist.js`
  and keep `test/checklist_parity_test.dart` passing (README: "When the website's checklist changes").
- Screens get trips only through `TripRepository` (`lib/offline/`), so the offline / online switch
  keeps working for every feature.
