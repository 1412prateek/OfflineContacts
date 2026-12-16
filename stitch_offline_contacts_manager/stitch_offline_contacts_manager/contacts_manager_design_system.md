---
name: "Contacts Manager — Material 3"
description: "Offline-first Android contacts design system built on Material Design 3 with indigo primary, tonal neutral surfaces, and clear sync status semantics."
---

## Overview

Contacts Manager is an offline-first Android contacts application designed for engineering clarity, speed, and reliability without internet connectivity. The visual language follows Material Design 3 principles: clean tonal surfaces, generous 12–16dp corner radii, clear typographic hierarchy, and unmistakable sync state indicators (pending, failed, synced, and offline).

The interface avoids decorative clutter in favor of scannable contact rows, crisp form validation, and immediate feedback when queued offline operations are waiting to synchronize.

## Colors

The palette is anchored by an Indigo primary (`#3F51B5` container, `#24389C` accessible light primary, `#BAC3FF` dark primary) over soft neutral surfaces. In light mode, pure white cards (`#FFFFFF`) sit on a soft light-grey canvas (`#F4F2FC` / `#FBF8FF`). In dark mode, deep neutral surfaces (`#121319`) step up cleanly through tonal containers (`#1A1B22`, `#1F1F26`, `#292930`) without pure black halation.

Semantic status colors communicate synchronization state alongside icons and labels:
- **Pending sync (Amber):** Used for queued offline mutations awaiting connectivity.
- **Failed sync (Red):** Used for errored sync operations and inline form validation errors.
- **Synced (Green):** Used for confirmed synchronized states.
- **Offline banner (Neutral Grey):** Used for the persistent non-intrusive offline connectivity indicator.
- **Pastel Avatars:** Soft pastel surfaces with high-contrast ink for initials fallbacks.

```yaml
colors:
  avatar-indigo: "#E0E7FF"
  on-avatar-indigo: "#312E81"
  avatar-teal: "#CCFBF1"
  on-avatar-teal: "#134E4A"
  avatar-rose: "#FFE4E6"
  on-avatar-rose: "#881337"
  avatar-amber: "#FEF3C7"
  on-avatar-amber: "#78350F"
  avatar-violet: "#EDE9FE"
  on-avatar-violet: "#4C1D95"
  avatar-sky: "#E0F2FE"
  on-avatar-sky: "#0C4A6E"
  light:
    primary: "#24389C"
    on-primary: "#FFFFFF"
    primary-container: "#3F51B5"
    on-primary-container: "#FFFFFF"
    secondary: "#565C84"
    on-secondary: "#FFFFFF"
    secondary-container: "#DEE0FF"
    on-secondary-container: "#12183D"
    tertiary: "#6C3400"
    on-tertiary: "#FFFFFF"
    tertiary-container: "#8F4700"
    on-tertiary-container: "#FFFFFF"
    error: "#BA1A1A"
    on-error: "#FFFFFF"
    error-container: "#FFDAD6"
    on-error-container: "#410002"
    pending: "#B45309"
    on-pending: "#FFFFFF"
    pending-container: "#FEF3C7"
    on-pending-container: "#78350F"
    success: "#15803D"
    on-success: "#FFFFFF"
    success-container: "#DCFCE7"
    on-success-container: "#14532D"
    offline-banner: "#E4E4E7"
    on-offline-banner: "#27272A"
    background: "#F4F2FC"
    on-background: "#1A1B22"
    surface: "#FBF8FF"
    surface-dim: "#DBD9E2"
    surface-bright: "#FFFFFF"
    surface-container-lowest: "#FFFFFF"
    surface-container-low: "#F4F2FC"
    surface-container: "#EFEDF6"
    surface-container-high: "#E9E7F0"
    surface-container-highest: "#E3E1EA"
    on-surface: "#1A1B22"
    surface-variant: "#E2E1F1"
    on-surface-variant: "#454652"
    outline: "#757684"
    outline-variant: "#C5C5D4"
    inverse-surface: "#2F3037"
    inverse-on-surface: "#F2EFF9"
    inverse-primary: "#BAC3FF"
    scrim: "#000000"
  dark:
    primary: "#BAC3FF"
    on-primary: "#08218A"
    primary-container: "#3F51B5"
    on-primary-container: "#FFFFFF"
    secondary: "#BEC4F2"
    on-secondary: "#272E53"
    secondary-container: "#3E446B"
    on-secondary-container: "#DEE0FF"
    tertiary: "#FFB784"
    on-tertiary: "#502500"
    tertiary-container: "#8F4700"
    on-tertiary-container: "#FFEDE4"
    error: "#FFB4AB"
    on-error: "#690005"
    error-container: "#93000A"
    on-error-container: "#FFDAD6"
    pending: "#FBBF24"
    on-pending: "#451A03"
    pending-container: "#78350F"
    on-pending-container: "#FEF3C7"
    success: "#4ADE80"
    on-success: "#052E16"
    success-container: "#14532D"
    on-success-container: "#DCFCE7"
    offline-banner: "#27272A"
    on-offline-banner: "#E4E4E7"
    background: "#121319"
    on-background: "#E3E1EA"
    surface: "#121319"
    surface-dim: "#121319"
    surface-bright: "#383940"
    surface-container-lowest: "#0D0E14"
    surface-container-low: "#1A1B22"
    surface-container: "#1F1F26"
    surface-container-high: "#292930"
    surface-container-highest: "#34343B"
    on-surface: "#E3E1EA"
    surface-variant: "#454652"
    on-surface-variant: "#C5C5D4"
    outline: "#8F909E"
    outline-variant: "#454652"
    inverse-surface: "#E3E1EA"
    inverse-on-surface: "#2F3037"
    inverse-primary: "#4355B9"
    scrim: "#000000"
```

## Typography

**Inter** handles all UI headlines, titles, body copy, and labels for crisp legibility on mobile Android viewports, while **Red Hat Mono** is reserved for technical timestamps, retry counters, and tabular sync metadata.

```yaml
typography:
  headline-lg:
    fontFamily: "Inter"
    fontSize: 28px
    fontWeight: 600
    lineHeight: 36px
    letterSpacing: -0.25px
  headline-md:
    fontFamily: "Inter"
    fontSize: 24px
    fontWeight: 600
    lineHeight: 32px
    letterSpacing: -0.2px
  headline-sm:
    fontFamily: "Inter"
    fontSize: 20px
    fontWeight: 600
    lineHeight: 28px
    letterSpacing: -0.1px
  title-lg:
    fontFamily: "Inter"
    fontSize: 22px
    fontWeight: 600
    lineHeight: 28px
    letterSpacing: 0px
  title-md:
    fontFamily: "Inter"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: 0.1px
  title-sm:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0.1px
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
    letterSpacing: 0.1px
  body-sm:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 16px
    letterSpacing: 0.2px
  label-lg:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0.1px
  label-md:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.3px
  label-sm:
    fontFamily: "Inter"
    fontSize: 11px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.4px
  mono-sm:
    fontFamily: "Red Hat Mono"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0px
```

## Layout & Spacing

Mobile-first single-column fluid layout sized for Android (`390px` viewport width) on a strict 4px/8px spacing grid. Screen horizontal padding is `16px`, card internal padding is `16px`, and list items use `12px` vertical rhythm with generous touch targets (`min-h-[48px]`).

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 12px
  gutter-lg: 16px
  gutter-xl: 24px
  section: 32px
  page-margin: 16px
```

## Elevation & Depth

Material Design 3 tonal elevation: cards rest on `surface-container-lowest` (white in light mode) or `surface-container-low` (elevated charcoal in dark mode) against the `background` canvas, using subtle `1px` `outline-variant` hairlines and light ambient shadows only on floating action buttons (FAB) and modal dialogs.

## Shapes

Generous, friendly Material 3 corner radii: `12px` (`md`) for inputs and compact chips, `16px` (`lg`) for contact cards, grouped detail sections, and FABs, `24px` (`xl`) for modal confirmation dialogs, and `9999px` (`full`) for search bars, status pills, and circular avatars.

```yaml
rounded:
  sm: 4px
  DEFAULT: 8px
  md: 12px
  lg: 16px
  xl: 24px
  full: 9999px
```

## Motion & Micro-interaction

Responsive, mechanical Android motion: button presses and chip taps settle in `100ms`, while dialogs and pull-to-refresh indicators decelerate smoothly in `200ms`. Shimmer placeholders animate opacity only without shifting layout.

```yaml
motion:
  state-change:
    duration: 100ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 200ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-exit:
    duration: 150ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

## Voice & Content Strategy

Clear, direct, reassuring Android utility copy in sentence case:
- **Tone:** Calm, factual, and helpful — never cute or alarmist.
- **Sync & Offline:** Always state what happens next ("You're offline. Changes will sync when you're back online.", "Works offline. Saved on this device and synced later.").
- **Actions:** Verb-first labels ("Save", "Retry", "Retry all", "Add contact", "Delete").
- **Errors:** Specific, actionable messages paired with a recovery button ("Retry").

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Avatar** → `@components/avatar.html` — `avatar-image`, `avatar-editable`
- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Chip** → `@components/chip.html` — `chip-action`, `chip-input`, `chip-with-icon`
- **Input Field** → `@components/input-field.html` — `input-field-text`, `input-field-icon`
- **Modal** → `@components/modal.html` — `modal-standard`, `modal-alert`, `modal-drawer`
- **Searchbar** → `@components/searchbar.html` — `searchbar-standard`, `searchbar-with-suggestions`
