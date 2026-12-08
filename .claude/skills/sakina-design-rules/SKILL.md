---
name: sakina-design-rules
description: The owner's binding design rules for this app (colour, icons, type scale, surfaces). Read before any UI change, design review or new screen, and check every change against the checklist at the end.
---

# Sakina / Tawabti design rules

These rules come from the app owner's review of the UI. They override general
defaults, including Apple's (iOS tints icons and text links; this app does not).
In the owner's words:

> «النهاري = ابيض او درجه من درجاته … ونفس الموضوع من الاسود»
> «الايقونات … مش بالوان الاساسي … ولا باي لون مختلف»
> «النصوص فيها كبيره وفيها صغير مفيش تنسيق»
> «الالوان مبتزله … نصوص بدرجه من اللون الاساسي … والحاويات»

## 1. Surfaces: white or black, and their greys only

| Mode  | Allowed surfaces |
|-------|------------------|
| Light | `#FFFFFF` (cards), `#F2F2F7` (page), the grey system fill `0x1F767680` |
| Dark  | `#000000` (page), `#1C1C1E` (cards), `#2C2C2E` (raised), fill `0x3D767680` |

- No coloured container anywhere: no brand-green hero card, no mint/tinted
  backgrounds, no gold, no tinted circles behind icons.
- Hierarchy comes from type, spacing and the card/page contrast, not colour.
- Glass (blur) only on the floating tab bar, with a neutral fill.

## 2. Text: never coloured

- Only `textPrimary` (label) and `textSecondary` (secondary label).
- Text on a filled tint control uses `onPrimary`.
- The only exception is an error message, in the error colour.

## 3. Icons: never coloured

- Icon-only buttons, app-bar actions, back chevron, tab bar: `textPrimary`.
- Decorative or leading icons (rows, section titles, empty states): `textSecondary`.
- Not the brand colour, not gold, not any other hue. A selected state is shown
  by a filled glyph, weight or a grey pill, not by colour.
- An icon inside a filled tint control (a filled button) uses `onPrimary`.

## 4. Where the brand tint is allowed

Only as the fill of an interactive control, or of progress:
a filled button, a switch's on track, a selected chip or calendar day, a slider,
a progress bar or ring, a checkbox. Secondary buttons are a grey capsule
(system fill) with a `textPrimary` label. Everything else is neutral.

Watch the widgets that colour themselves: `CupertinoButton`,
`CupertinoDialogAction` and the Cupertino nav bar take `CupertinoTheme`'s
primary (kept at `textPrimary` in `app_theme.dart`). Dialogs use `AlertDialog`
with a grey `TextButton` and a `FilledButton` (red only when it erases data);
no `CupertinoAlertDialog`.

## 5. Type scale (one ramp, iOS sizes)

Use only these `TextTheme` roles; never set `fontSize` in a screen.

| Role | iOS style | Size | Weight | Use |
|------|-----------|------|--------|-----|
| displayLarge  | Large Title | 34 | 700 | reserved: a root screen's large title |
| displayMedium | Title 1     | 28 | 700 | the one hero value on a screen (next prayer) |
| headlineLarge / displaySmall | Title 2 | 22 | 700 | hero secondary value, stat numbers |
| headlineSmall / headlineMedium | Title 3 | 20 | 700 | section title above cards |
| titleLarge / titleMedium | Headline | 17 | 600 | nav title, card title, emphasised row |
| bodyLarge  | Body        | 17 | 400 | row titles, content text |
| titleSmall | Subheadline | 15 | 600 | small emphasised label |
| bodyMedium | Subheadline | 15 | 400 | supporting text, row values |
| labelLarge | (control)   | 15 | 600 | buttons, segments, chips |
| bodySmall  | Footnote    | 13 | 400 | captions, hints, section headers/footers (secondary) |
| labelMedium | Footnote   | 13 | 600 | badges, pills |
| labelSmall | Caption 2   | 11 | 400 | tab-bar labels |

Rules:
- Same job, same role on every screen: every card title is `titleLarge`, every
  row title `bodyLarge`, every section title `headlineSmall`.
- Siblings in one list share one size; emphasis is weight, not size.
- Sheet and dialog titles: `titleLarge`. An empty-state sentence where a value
  would sit: `bodyLarge`, not the value's role.
- Reading text (dhikr, library): `headlineMedium` at weight 400, line height
  1.8–1.9.
- Documented exceptions only: the tasbih counter numeral, reading text
  (Quran/dhikr/hadith in the reading font at the user's size), the
  home-widget previews, which copy the Android widget, and the umrah step
  button's label (`headlineLarge`: a thumb-zone action pressed while walking).
- Sizes scale with the user's font-size setting (the theme multiplies them).

## 6. Components

- Cards: radius 24, no border, light shadow in light mode, none in dark.
- Grouped lists: header outside the card (footnote, secondary), rows inside,
  inset separators.
- Two-way or three-way choices: `SakinaSegmentedControl`, not chips.
- Add actions: a "+" in the app bar, plus a text button in the empty state,
  not a floating button.

## Checklist before handing over a UI change

1. Any `primary`, gold or hue on a `Text`, an `Icon` or a container? Remove it,
   unless it fills an interactive control or progress (section 4).
2. Any `fontSize:` or a role used for a job it is not mapped to? Fix it.
3. Light mode only white/greys, dark mode only black/greys?
4. Verified on a real device (see `android-device-qa`) in light and dark.
