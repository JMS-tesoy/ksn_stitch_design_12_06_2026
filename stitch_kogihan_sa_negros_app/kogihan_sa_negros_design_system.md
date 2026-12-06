---
name: "Kogihan Sa Negros"
description: "Clean, trustworthy, nature-inspired mobile design system for a land and property listing marketplace in Negros Island, Philippines."
---

## Overview

**Kogihan Sa Negros (KSN)** is a land and property listing marketplace built for Negros Island, Philippines—connecting buyers, families, and investors with verified agricultural, residential, coastal, and commercial lots. The interface is clean, trustworthy, and nature-inspired: crisp white backgrounds let aerial lot photography and interactive maps take center stage, anchored by a deep tropical green primary and warm sand secondary accents.

The design style blends **Minimalism** with **Modern Mobile Utility**: generous breathing room, 16px rounded cards, clear typographic hierarchy in Inter, and photo-first framing that builds confidence in high-stakes real estate decisions.

## Colors

The palette pairs a deep Negros forest green (`#1B4D3E`) with warm coastal sand (`#D9C7A3` / `#F1DEB8`) against a pure white (`#FFFFFF`) background.

- **Primary (`#1B4D3E`):** Deep green representing Negros' lush highlands and agricultural heritage. Used for the splash canvas, primary CTAs, active role selections, and key brand moments.
- **Secondary / Warm Sand (`#F1DEB8` / `#D9C7A3`):** Warm, earthy sand tones used for secondary containers, subtle highlights, and map/property accents.
- **Background & Surface (`#FFFFFF`):** Crisp white canvas for maximum clarity and photo-first presentation, stepped softly with `#F5F6F3` and `#EDEEEB` for inputs and inactive cards.

```yaml
colors:
  primary: "#1B4D3E"
  on-primary: "#FFFFFF"
  primary-container: "#BAEED9"
  on-primary-container: "#002117"
  secondary: "#6A5D40"
  on-secondary: "#FFFFFF"
  secondary-container: "#F1DEB8"
  on-secondary-container: "#3A2F16"
  warm-sand: "#D9C7A3"
  on-warm-sand: "#231A04"
  tertiary: "#4C221C"
  on-tertiary: "#FFFFFF"
  background: "#FFFFFF"
  on-background: "#191C1B"
  surface: "#FFFFFF"
  on-surface: "#191C1B"
  surface-container-low: "#F6F7F4"
  surface-container: "#EDEEEB"
  surface-container-high: "#E2E3E0"
  on-surface-variant: "#404945"
  outline: "#707974"
  outline-variant: "#C0C9C3"
  error: "#BA1A1A"
  on-error: "#FFFFFF"
  error-container: "#FFDAD6"
  on-error-container: "#93000A"
```

## Typography

**Inter** is used across all headline, body, and label roles for crisp legibility on mobile screens, clear tabular numerals for lot sizes and prices, and a modern, trustworthy tone.

```yaml
typography:
  display-lg:
    fontFamily: "Inter"
    fontSize: 36px
    fontWeight: 700
    lineHeight: 44px
    letterSpacing: -0.5px
  display-lg-mobile:
    fontFamily: "Inter"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 34px
    letterSpacing: -0.4px
  headline-lg:
    fontFamily: "Inter"
    fontSize: 32px
    fontWeight: 700
    lineHeight: 40px
    letterSpacing: -0.4px
  headline-md:
    fontFamily: "Inter"
    fontSize: 24px
    fontWeight: 700
    lineHeight: 30px
    letterSpacing: -0.3px
  headline-sm:
    fontFamily: "Inter"
    fontSize: 20px
    fontWeight: 600
    lineHeight: 26px
    letterSpacing: -0.2px
  title-md:
    fontFamily: "Inter"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 22px
    letterSpacing: 0px
  body-lg:
    fontFamily: "Inter"
    fontSize: 16px
    fontWeight: 400
    lineHeight: 24px
    letterSpacing: 0px
  body-md:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  label-lg:
    fontFamily: "Inter"
    fontSize: 15px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0px
  label-md:
    fontFamily: "Inter"
    fontSize: 13px
    fontWeight: 500
    lineHeight: 18px
    letterSpacing: 0.1px
  label-sm:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.2px
```

## Layout & Spacing

Designed mobile-first for a `390px` viewport using a single-column fluid grid with `20px` horizontal page margins and a strict `4px`/`8px` spacing scale. Onboarding and auth screens keep generous vertical breathing room so photography, map illustrations, and form controls never feel cramped.

```yaml
spacing:
  xs: 4px
  sm: 8px
  md: 12px
  lg: 16px
  xl: 20px
  2xl: 24px
  3xl: 32px
  4xl: 48px
```

## Elevation & Depth

Kogihan Sa Negros relies on **Tonal Layers and Crisp Hairline Borders** rather than heavy drop shadows. White cards sit over subtle `#F6F7F4` containers or carry `1px` `outline-variant` borders (`#C0C9C3`). Primary actions and selected role cards use solid deep green fills or a `2px` `primary` border with a soft green tint. Floating navigation docks and modal filter overlays use `shadow-lg` with a `1px` `outline-variant` border for clear separation above scrolling content or maps.

## Shapes

Cards, photo frames, and primary containers use `16px` (`rounded-lg`) corners to feel approachable and modern. Inputs and buttons use `12px` (`rounded-md`), while pagination dots and status chips use `9999px` (`rounded-full`).

```yaml
rounded:
  sm: 8px
  md: 12px
  DEFAULT: 16px
  lg: 16px
  xl: 24px
  full: 9999px
```

## Motion & Micro-interaction

Transitions are calm and grounded, echoing the unhurried trust of land ownership. Button presses and role-card selections respond immediately (`120ms`), while onboarding slides and auth tab switches ease smoothly (`250ms`).

```yaml
motion:
  state-change:
    duration: 120ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 250ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
```

## Voice & Content Strategy

- **Tone of voice:** Warm, grounded, and trustworthy. Clear and direct without real-estate hype or jargon.
- **Capitalisation:** Sentence case for headlines, form labels, and buttons (e.g., `"Find your land in Negros."`, `"Browse land across Negros"`, `"Continue with Google"`).
- **Button and action labels:** Concise action phrases (`Next`, `Skip`, `Create account`, `Log in`).

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Input Field** → `@components/input-field.html` — `input-field-text`, `input-field-icon`
- **Typography** → `@components/typography.html` — `typography-display`, `typography-body`, `typography-label`
- **Floating Bottom Navigation Dock** — `rounded-xl` (`24px`) floating pill container (`bg-surface`, `1px` `outline-variant` border, `shadow-lg`, `4px` inner padding, `16px` horizontal inset) with `bg-primary` / `text-on-primary` `rounded-md` (`12px`) active tab pills, `20px` icons, and an `8px` `bg-error` unread indicator dot on the Messages tab (5 tabs in Buyer shell; 4 tabs in Agent shell).

