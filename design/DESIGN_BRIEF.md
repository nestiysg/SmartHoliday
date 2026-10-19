# Smart Holiday app: design brief (first draft, for review)

Status: **graphic mockups only, waiting for comments before full development.**
Live screens: https://claude.ai/artifact/EDtqELr1dGiKx6huWqzugT (sources in `design/screens/`, PNG captures in `design/captures/`).

## What the app is

The phone app (iPhone + Android) for **Smart Holiday**, the AI trip planner on nestiy.com
(`smart-holiday.html` in the WebSite repo). It brings every website feature to the phone, with
Nestiy as the guide, in a clean, card-based layout similar to the reference screenshot.

## Features carried over from nestiy.com

| Website feature | App screen |
| --- | --- |
| Plan form: destinations, budget + currency (SGD default), travelling from, travel class (Luxury / Middle / Budget), adults, children + ages, nationality, travel dates; every field optional; quick ideas ("Japan for 2, mid-range, SGD 6,000") | 3 · Plan a trip, quick prompts on 2 · Explore |
| Terms acceptance before every plan, free monthly allowance (`tripsPerMonth`) | 3 · Plan a trip (tick box + "2 of 2 free plans left") |
| Plan made in steps (flights & hotels, day-by-day & events, visa, costs) | 4 · Nestiy is planning (progress, can leave the app) |
| Plan: flights, hotels, day-by-day itinerary, extra places, food, local transport, visa & entry rules with source, cost breakdown, budget status + options, tips, price ranges | 5 · Trip plan (budget meter + tabs Overview / Days / Flights / Hotels / Visa / Costs) |
| Download PDF, share | 5 · Trip plan header buttons |
| Travel checklist per traveller, plug / voltage / money / weather facts, "Buy" links | 6 · Travel checklist |
| My trips | Trips tab, upcoming trip card on Explore |
| My travel globe: visited / planned countries, flight arcs, "I went", share picture + link | 7 · My travel globe |
| One Nestiy account, Google sign-in, plans & billing | 1 · Welcome, 8 · Profile & sync |
| Travel Bag (website v57/v58): per trip, groups per traveller or "Shared" holding PDFs, photos, links and notes; search across and within groups; rename / move; storage shared with Smart Office (free 10 MB) | 9 · Travel Bag, 10 · Bag group, 11 · Add to bag ("Travel Bag" button on 5 · Trip plan). The app adds "Scan with camera" |

## One account, app and web

Same approach the Smart Office app already uses (see WebSite `README.md`):

- The app signs in to the **same Nestiy accounts** through the same `/api` (`auth.php`):
  email + password, Google, and Sign in with Apple (required by the App Store when Google is offered).
- It sends `X-Nestiy-Client: smart-holiday-app`; login returns a `token`, sent back as `X-Nestiy-Token`.
- Trips, checklist ticks, "I went" and the globe are stored on the server (`trips` table and
  `holiday.php` actions: `plan`, `step`, `job`, `list`, `get`, `checklist`, `visited`, `share_map`,
  `unshare_map`, `delete`) and the Travel Bag (`bag.php`, `bag_groups` / `bag_items`), so work started in the app continues on nestiy.com and back.
- A plan started in the app keeps running on the server; it appears in My trips on both.
- Plan limits are checked by the server, so they are the same everywhere. Plans are bought on the website.
- Saves send the last-known `updatedAt`; if the trip changed elsewhere the server answers 409 and the
  app reloads it instead of overwriting.
- Delete account in Profile (required by both stores).

## Look and feel

- **Nestiy** (from `brand/NESTIY_CHARACTER.md`) appears beside content, never instead of the
  official green house logo. Poses used: hello (welcome), front (avatar, search), talking (Ask
  Nestiy), idea (form tip), thinking (loading), celebrate (plan ready), wink (checklist progress),
  flying (globe), travel (Travel Bag), sleeping (empty states), oops (errors).
- Font: Nunito (rounded, friendly; matches the website's headings).
- Large rounded cards (22–32 px radius), soft shadows, pill buttons and chips, simple stroke icons,
  big touch targets (44 px+), bottom tab bar: Explore · Trips · **Plan** (raised button) · Globe · Profile.

### Themes

| Token | Light ("Nestiy sky") | Dark ("Nestiy twilight") |
| --- | --- | --- |
| Background | `#F6F7FB` | `#121733` |
| Card | `#FFFFFF` | `#1C2246` |
| Soft card | `#EFF1F8` | `#262D5A` |
| Text | `#1C2340` | `#F4F2FA` |
| Secondary text | `#5B6280` | `#B0B4D2` |
| Primary button | `#D45F57` (white text) | `#F6B98A` (navy text) |
| Accent text | `#C24E47` | `#F6B98A` |
| Sky panel | `#DCEEFB` | `#1A2350` |
| Peach / sky / lavender tints | `#FDEBD9` / `#E6F2FB` / `#EEEAFB` | `#3A2F4C` / `#1D2A57` / `#2B2A5C` |
| Saved / synced (mint) | `#E0F4EA` + `#2E7D57` | `#1E3B3B` + `#86DDB0` |

Profile offers Light / Dark / Auto (follows the phone).

## Open questions for review

1. Screens and order OK? Anything to add (e.g. a separate "My trips" list, onboarding tour)?
2. Colours: coral primary in light, peach-gold in dark — keep, or closer to the website's current theme?
3. Tech: React Native (Expo) like a typical cross-platform app, or match the Smart Office app's stack?
4. App name in the stores: "Smart Holiday by Nestiy"?
