# Developer Handoff — Kogihan Sa Negros (KSN)

A concise engineering reference for implementing the **Kogihan Sa Negros** mobile marketplace in **Flutter** (VS Code). Export this workspace (`Cmd/Ctrl+Shift+E` → **ZIP**) to access all HTML/Tailwind screen prototypes, `DESIGN.md`, `components/`, and raster assets under `images/`.

---

## 1. Design System & Flutter `ThemeData` Tokens

**Typography:** `Inter` (`google_fonts` package) across all roles, using tabular numerals (`FontFeature.tabularFigures()`) for lot prices, sizes (sqm/ha), and coordinates.

### Color Palette (`ColorScheme.light`)
| Token | Hex | Flutter Usage |
| :--- | :--- | :--- |
| `primary` | `#1B4D3E` | Primary CTAs, active nav pills, selected role borders, splash |
| `onPrimary` | `#FFFFFF` | Text/icons on primary fills |
| `primaryContainer` | `#BAEED9` | Active chips, verified badges, subtle green highlights |
| `onPrimaryContainer` | `#002117` | Text/icons inside primary containers |
| `secondary` | `#6A5D40` | Secondary accents, coastal/land tags |
| `secondaryContainer` | `#F1DEB8` | Warm sand highlights, featured tags |
| `warmSand` (custom) | `#D9C7A3` | Map/property warm accents (`#231A04` on-warm-sand) |
| `tertiary` | `#4C221C` | Earthy accent badges |
| `background` / `surface` | `#FFFFFF` | Page canvas & elevated card surfaces |
| `onSurface` | `#191C1B` | Primary headings & body text |
| `onSurfaceVariant` | `#404945` | Subtitles, metadata, inactive icons |
| `surfaceContainerLow` | `#F6F7F4` | Tonal section backgrounds, search bars |
| `surfaceContainer` | `#EDEEEB` | Input fields, inactive pill containers |
| `surfaceContainerHigh` | `#E2E3E0` | Pressed states, dividers |
| `outline` | `#707974` | Focused input borders, secondary outlines |
| `outlineVariant` | `#C0C9C3` | `1px` hairline card & dock borders |
| `error` | `#BA1A1A` | Validation errors, unread message dot |

### Typography Scale (`Inter`)
- **Display Lg / Mobile:** `36px` (`700`, `-0.5`) / `28px` (`700`, `-0.4`)
- **Headline Lg / Md / Sm:** `32px` (`700`) / `24px` (`700`) / `20px` (`600`)
- **Title Md:** `16px` (`600`, `22px` line height)
- **Body Lg / Md:** `16px` (`400`) / `14px` (`400`)
- **Label Lg / Md / Sm:** `15px` (`600`) / `13px` (`500`) / `12px` (`500`)

### Spacing, Radii & Elevation
- **Viewport & Grid:** `390px` mobile-first baseline, `20px` horizontal page padding, `4px`/`8px` spacing scale (`4, 8, 12, 16, 20, 24, 32, 48`).
- **Border Radii:** `8px` (`sm`), `12px` (`md` — buttons/inputs/active dock pill), `16px` (`lg` — cards/photo frames), `24px` (`xl` — floating dock/sheets), `9999px` (`full` — pills/dots).
- **Elevation:** Minimal drop shadows; rely on tonal surface steps (`#FFFFFF` over `#F6F7F4`) and `1px` `outlineVariant` (`#C0C9C3`) borders. Use `shadow-lg` only on the floating bottom dock and modal sheets.
- **Motion:** `120ms` (`easeOut`) for taps/selections; `250ms` (`cubic-bezier(0.2, 0, 0, 1)`) for sheets and tab transitions.

---

## 2. Navigation & `go_router` Architecture

Organize the app into three route branches with `StatefulShellRoute.indexedStack` for the Buyer and Agent bottom docks:

### A. Onboarding & Auth (`/onboarding/*`, `/auth/*`)
- `/splash` → `Splash`
- `/onboarding/browse` → `OnboardingBrowse`
- `/onboarding/map` → `OnboardingMap`
- `/auth` → `Auth` (Sign up / Log in tabs), `/auth/login`, `/auth/google-picker`
- `/auth/verify-email`, `/auth/resend-email`, `/auth/account-verified`
- `/auth/forgot-password`, `/auth/reset-otp`, `/auth/password-updated`
- `/auth/complete-profile` (Buyer vs. Agent role selection)

### B. Buyer Shell & Flows (`/buyer/*`)
- **5-Tab Shell:**
  1. `/buyer/home` (`Home`) → `/search`, `/filter-sheet`, `/results-list`, `/notifications`, `/buying-guide`, `/loan-calculator`
  2. `/buyer/map` (`MapView`) → `/map-filter-overlay` (modal overlay: Map style Terrain/Satellite/Street, Layers, Pin display, Search area)
  3. `/buyer/saved` (`SavedLots`) → `/compare-lots`
  4. `/buyer/messages` (`Messages`)
  5. `/buyer/profile` (`Profile`) → `/profile/edit`, `/profile/settings`, `/profile/visits`, `/buyer/inquiries`, `/buyer/reservations`
- **Property & Transaction Flow:**
  - `/property/:id` (`PropertyDetails1`, `PropertyDetails2`, `PropertyDetails3`) → `/property/:id/gallery`, `/agent/:id` (`AgentProfile`)
  - `/property/:id/inquiry` (`SendInquiry`)
  - `/property/:id/schedule-visit` → `/booking-confirmation`
  - `/property/:id/reserve` → `/reservation-confirmed`

### C. Agent Shell & Flows (`/agent/*`)
- **4-Tab Shell:**
  1. `/agent/dashboard` (`AgentDashboard`)
  2. `/agent/leads` (`AgentLeads`)
  3. `/agent/listings` (`ManageListings`) → `/agent/post-listing` → `/agent/post-listing/media` → `/agent/listing-published`, `/agent/boost-listing`
  4. `/agent/profile` (reuses Profile/Settings) → `/agent/billing`

---

## 3. Shared Components & App Shells

Reference canonical HTML/Tailwind implementations in `components/`:
- **Floating Bottom Navigation Dock:**
  - Container: `16px` horizontal inset, `12px` bottom margin, `rounded-xl` (`24px`), `bg-surface` (`#FFFFFF`), `1px` `outlineVariant` border, `shadow-lg`, `4px` inner padding.
  - Active Tab: `bg-primary` (`#1B4D3E`) pill with `12px` radius (`rounded-md`), `#FFFFFF` `20px` icon + `label-sm` text.
  - Inactive Tab: `#404945` (`onSurfaceVariant`) icon + text.
  - **Messages Tab Badge:** `8px` `bg-error` (`#BA1A1A`) dot positioned at top-right of the icon when unread messages exist (hidden when on the Messages tab).
- **Cards (`components/card.html`):** Elevated lot cards (`16px` radius, `1px` `#C0C9C3` border, 16:9 or 4:3 aerial photo header, tabular price + sqm badge, verified title tag).
- **Buttons (`components/button.html`):** `48px`–`52px` height, `12px` radius, `label-lg` (`15px` `600`).
- **Inputs (`components/input-field.html`):** `48px` height, `#EDEEEB` fill, `12px` radius, leading icon, `#1B4D3E` focus ring.

---

## 4. Recommended Flutter Stack & Core Models

- **VS Code Setup:** Flutter SDK + Dart/Flutter VS Code extensions (`Dart-Code.flutter`).
- **Packages:** `go_router` (nested tab shells), `flutter_riverpod` (auth, filters, saved state), `google_fonts` (Inter), `flutter_map` or `google_maps_flutter` (Negros Island pins, clustering, polygon lot boundaries), `cached_network_image`, `intl` (PHP `₱` currency formatting).
- **Core Data Entities:**
  - `User` (`id`, `name`, `email`, `role: buyer|agent`, `verified`, `avatarUrl`)
  - `LotListing` (`id`, `title`, `municipality`, `province`, `pricePhp`, `areaSqm`, `zoning: agricultural|residential|coastal|commercial`, `titleStatus: clean|titled|taxDec`, `latLng`, `polygonCoords`, `photos[]`, `agentId`, `isBoosted`)
  - `MapFilterState` (`mapStyle: terrain|satellite|street`, `layers: {boundaries, roads, floodHazard, landmarks}`, `pinDisplay: price|cluster`, `searchRadiusKm`)
  - `Inquiry` / `SiteVisit` / `Reservation` (`id`, `lotId`, `buyerId`, `agentId`, `status`, `scheduledAt`, `depositPhp`)
  - `MessageThread` (`id`, `lotId`, `participants[]`, `lastMessage`, `unreadCount`)

---

## 5. Coding Assistant Instructions (VS Code / Copilot / Cursor / Claude)

Copy or reference this section when instructing an AI coding assistant in VS Code to scaffold the Flutter project from the exported ZIP:

1. **Read First:** Inspect `DESIGN.md`, `tailwind.config.js`, `components/*.html`, and this document before generating any Dart code. Treat `screens/<screen-id>/<Title>.html` as the visual and copy source of truth for each screen.
2. **Build Order:**
   - **Step 1 — Theme & Core:** Create `lib/theme/app_theme.dart` (`ThemeData` using Section 1 colors, `Inter` via `google_fonts`, and `tabularFigures` helper), `lib/models/` (Section 4 entities), and mock fixture data matching the Negros Island listings in the HTML screens.
   - **Step 2 — Shared Widgets:** Build `lib/widgets/` matching `components/` (`KsnButton`, `KsnTextField`, `KsnLotCard`, and `KsnFloatingDock` with the 5-tab Buyer / 4-tab Agent variants and unread `bg-error` dot).
   - **Step 3 — Routing:** Set up `lib/router/app_router.dart` with `go_router` and `StatefulShellRoute.indexedStack` for the Buyer and Agent shells (Section 2).
   - **Step 4 — Screens by Flow:** Implement **Onboarding & Auth** first, then **Buyer Discovery & Map** (including `MapFilterOverlay` modal sheet), then **Property Details & Reservation**, and finally **Agent & Seller Flow**.
3. **Visual Fidelity Rules:**
   - Keep `20px` horizontal page padding, `16px` card radii, `1px` `#C0C9C3` hairline borders, and crisp `#FFFFFF` / `#F6F7F4` tonal layering—avoid heavy Material drop shadows except on the floating bottom dock and modal sheets.
   - Copy raster assets from `images/` into `assets/images/` and register them in `pubspec.yaml` rather than using broken network placeholders.
   - Verify each flow on a `390x844` mobile emulator/device before moving to the next flow.

