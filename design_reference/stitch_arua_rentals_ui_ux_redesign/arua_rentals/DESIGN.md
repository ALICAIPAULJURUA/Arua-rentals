---
name: Arua Rentals
colors:
  surface: '#faf8ff'
  surface-dim: '#d2d9f4'
  surface-bright: '#faf8ff'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#f2f3ff'
  surface-container: '#eaedff'
  surface-container-high: '#e2e7ff'
  surface-container-highest: '#dae2fd'
  on-surface: '#131b2e'
  on-surface-variant: '#404944'
  inverse-surface: '#283044'
  inverse-on-surface: '#eef0ff'
  outline: '#707974'
  outline-variant: '#bfc9c3'
  surface-tint: '#306855'
  primary: '#003426'
  on-primary: '#ffffff'
  primary-container: '#0f4c3a'
  on-primary-container: '#82bba4'
  inverse-primary: '#99d3ba'
  secondary: '#904d00'
  on-secondary: '#ffffff'
  secondary-container: '#fe932c'
  on-secondary-container: '#663500'
  tertiary: '#003516'
  on-tertiary: '#ffffff'
  tertiary-container: '#004e23'
  on-tertiary-container: '#75c085'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#b4efd6'
  primary-fixed-dim: '#99d3ba'
  on-primary-fixed: '#002117'
  on-primary-fixed-variant: '#15503e'
  secondary-fixed: '#ffdcc3'
  secondary-fixed-dim: '#ffb77d'
  on-secondary-fixed: '#2f1500'
  on-secondary-fixed-variant: '#6e3900'
  tertiary-fixed: '#a6f4b5'
  tertiary-fixed-dim: '#8bd79b'
  on-tertiary-fixed: '#00210b'
  on-tertiary-fixed-variant: '#005226'
  background: '#faf8ff'
  on-background: '#131b2e'
  surface-variant: '#dae2fd'
typography:
  display:
    fontFamily: Space Grotesk
    fontSize: 36px
    fontWeight: '700'
    lineHeight: 44px
    letterSpacing: -0.02em
  headline-lg:
    fontFamily: Space Grotesk
    fontSize: 30px
    fontWeight: '700'
    lineHeight: 38px
    letterSpacing: -0.015em
  headline-lg-mobile:
    fontFamily: Space Grotesk
    fontSize: 24px
    fontWeight: '700'
    lineHeight: 32px
    letterSpacing: -0.01em
  headline-md:
    fontFamily: Space Grotesk
    fontSize: 22px
    fontWeight: '600'
    lineHeight: 28px
  headline-sm:
    fontFamily: Space Grotesk
    fontSize: 18px
    fontWeight: '600'
    lineHeight: 24px
  body-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
  body-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 14px
    fontWeight: '400'
    lineHeight: 20px
  body-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 12px
    fontWeight: '400'
    lineHeight: 16px
  label-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 14px
    fontWeight: '600'
    lineHeight: 20px
    letterSpacing: 0.01em
  label-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 12px
    fontWeight: '600'
    lineHeight: 16px
    letterSpacing: 0.02em
  label-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 11px
    fontWeight: '700'
    lineHeight: 14px
    letterSpacing: 0.04em
rounded:
  sm: 0.125rem
  DEFAULT: 0.25rem
  md: 0.375rem
  lg: 0.5rem
  xl: 0.75rem
  full: 9999px
spacing:
  gutter: 1rem
  gutter-desktop: 1.5rem
  margin: 1rem
  margin-desktop: 2.5rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 1rem
  space-lg: 1.5rem
  space-xl: 2.5rem
---

## Brand & Style
The design system serves as an institutional yet accessible digital backbone for real estate and local trades across Arua City and the greater West Nile sub-region. It balances civic authority, security, and market vitality.

The aesthetic is Modern Civic Functionalism—clean, robust, and disciplined. It borrows from tactile utility and structured clarity rather than superficial trends. Visual interfaces must instill absolute trust for high-value financial actions (land leasing, long-term rentals, artisan hiring) across heterogeneous mobile screen tiers and outdoor lighting conditions. Layouts prioritize rapid visual parsing, explicit structural bounds, and dignified communal warmth.

## Colors
The palette grounds the interface in stability, validation, and clarity:

- **Primary (`#0F4C3A`)**: Deep West Nile Forest Green. Anchors primary navigation, structural headers, high-level confirmations, and principal interactive controls. Communicates grounded civic authority and operational longevity.
- **Secondary (`#D97706`)**: Warm Ochre / Sun Gold. Reserved for trust-markers: verified landlord emblems, star ratings, artisan credential tags, and active status callouts. Must retain AA contrast over light neutral surfaces.
- **Tertiary (`#166534`)**: Mid Forest Emerald. Used for positive verification metrics, instant booking confirmations, active availability states, and success indicators.
- **Neutral (`#0F172A`)**: Dark Slate. Provides decisive contrast for all typography and micro-copy.
- **Canvas & Surface Base**: Light Stone (`#F8FAFC`) with card surfaces resting on crisp White (`#FFFFFF`) and architectural demarcation borders set in Slate Mist (`#E2E8F0`).
- **Semantic Accents**: Emergency repair / overdue rent alerts use Crimson Ruby (`#DC2626`), in-progress tasks use Sun Amber (`#D97706`), and reconciled accounts utilize Deep Emerald (`#166534`).

## Typography
The system deploys **Space Grotesk** for structural headlines and monetary data, paired with **Plus Jakarta Sans** for high-legibility interface copy. Space Grotesk provides a geometric, structured, architectural stance that prevents financial figures from blurring during field operations. Plus Jakarta Sans offers wide counters and open apertures designed specifically to withstand low-cost Android rendering engines, varied sub-pixel layouts, and aggressive OS font scaling.

Typography scales are calculated to ensure that titles do not break awkwardly when text accessibility scaling is increased up to 130% on mobile viewports.

## Layout & Spacing
The layout follows an 8pt architectural rhythm, utilizing an adaptable fluid grid:
- **Mobile (<640px)**: 4-column layout, 16px (`1rem`) outer canvas margins, and 16px gutters. Elements stack vertically, prioritizing rapid thumb reach for filter bars and inquiry action trays.
- **Tablet (641px–1024px)**: 8-column layout, 24px (`1.5rem`) margins, enabling dual-column master-detail property lists and artisan profile views.
- **Desktop (>1024px)**: 12-column layout bounded to a 1280px max-width container with 40px (`2.5rem`) outer canvas margins, allowing persistent split views (interactive map on the right, listings on the left).

Spacing tokens govern component boundaries and layout gutters without influencing structural lines. Density must allow effortless outdoor tapping without accidental touch triggers.

## Elevation & Depth
Depth relies on structural surface tiering paired with low-contrast structural outlines rather than heavy drop shadows, ensuring clarity on transreflective mobile screens in direct sunlight:

- **Level 0 (Canvas Ground)**: `#F8FAFC` base tone. Completely flat.
- **Level 1 (Card & Content Blocks)**: `#FFFFFF` surface accompanied by a 1px solid border in `#E2E8F0`. When elevation is required, apply a crisp ambient shadow: `box-shadow: 0 1px 3px 0 rgba(15, 23, 42, 0.06), 0 1px 2px -1px rgba(15, 23, 42, 0.04)`.
- **Level 2 (Dropdowns, Floating Filters, Tooltips)**: `#FFFFFF` surface with a 1px border in `#CBD5E1` and an elevated shadow: `box-shadow: 0 4px 6px -1px rgba(15, 23, 42, 0.08), 0 2px 4px -2px rgba(15, 23, 42, 0.06)`.
- **Level 3 (Modal Sheets, Bottom Drawers)**: `#FFFFFF` bounded by a 1px border in `#94A3B8` and a deep perimeter shadow: `box-shadow: 0 20px 25px -5px rgba(15, 23, 42, 0.12), 0 8px 10px -6px rgba(15, 23, 42, 0.08)`.

Scrim overlays for dialogs and mobile side sheets use `#0F172A` at 60% opacity with a subtle 2px backdrop blur.

## Shapes
A conservative, structural shape language is maintained across all viewports. Utilizing Level 1 Soft shapes ensures interfaces feel solid, reliable, and architectural rather than juvenile or overly relaxed:
- Base components (Inputs, standard buttons, listing thumbnails): `0.25rem` (4px).
- Containers (`rounded-lg` - Cards, dialog containers, floating interaction sheets): `0.5rem` (8px).
- Surface Panels (`rounded-xl` - Main modal wrappers): `0.75rem` (12px).
- Badges, status tags, and avatar clips use fully circular geometry (`rounded-full`) to immediately distinguish metadata markers from interactive structural cards.

## Components

### Buttons
- **Primary**: Solid `#0F4C3A` background, `#FFFFFF` text, 4px border radius. Min height 48px to accommodate one-handed mobile interactions. Focus ring: 2px offset with `#166534`.
- **Secondary (Verified / High Attention)**: `#D97706` background, `#FFFFFF` text. Used for immediate booking actions and call-to-actions linking to escrow or validation steps.
- **Outline / Neutral**: `#FFFFFF` background, `#0F172A` text, 1.5px solid border in `#CBD5E1`.

### Chips & Badges
- **Verified Host/Landlord Badge**: `#FEF3C7` background, `#92400E` text, accompanied by an Ochre SVG shield icon. Set with `label-sm` typography and fully rounded pill shape.
- **Availability Chips**: `#DCFCE7` background, `#166534` text for available units; `#FEE2E2` background, `#991B1B` text for booked/leased inventory.
- **Filter Chips**: 4px radius, 1px border `#E2E8F0`, transitioning to solid `#0F4C3A` text and `#0F4C3A` tint (`#F0FDF4`) when active.

### Cards (Property & Artisan)
- Built on `#FFFFFF` with a 1px `#E2E8F0` perimeter border and 8px border radius.
- Imagery utilizes a fixed 16:10 aspect ratio with an embedded price pill overlay anchored to the top-left (Space Grotesk typography) and verified host badge at the top-right.
- Structural card bottom section enforces strict 16px padding containing location micro-copy, bedroom/amenity spec dividers, and a direct inquiry touchpoint.

### Input Fields
- Enclosed with a solid 1.5px border in `#CBD5E1`, resting on `#FFFFFF` background.
- Label positioned persistently above the input in `label-md` using `#0F172A`. Helper text in `body-sm` (`#64748B`).
- Active focus state shifts the border to `#0F4C3A` with an ambient ring: `0 0 0 3px rgba(15, 76, 58, 0.15)`.

### Checkboxes & Radios
- Sized at 20x20px with a 44px invisible tap target overlay for field durability.
- Selected checkbox: `#0F4C3A` background with crisp white checkmark check iconography.

### Additional Specialized Components
- **Direct Agent Contact Drawer**: A sticky bottom tray on mobile viewports containing verified phone and WhatsApp dispatch actions, styled with high-contrast emerald and slate accents.
- **Price Transparency Breakdown**: A tabular card listing rent, tenancy deposit, and council utility levies separated by horizontal `#E2E8F0` rule lines.