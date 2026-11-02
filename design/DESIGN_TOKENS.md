# Ajerni design tokens (read from the design screens; use these, don't eyeball PNGs)

Screen size: 390 wide. Screens in `design/screens/en` and `design/screens/ar`. Tall screens scroll; the bottom bar floats.

## Colors
| Token | Hex | Use |
|---|---|---|
| green (primary) | #23402F | header band, active chips, nav bar, prices, headings |
| greenSoft | #34543F | icon buttons on green, active nav pill |
| sand (background) | #EFE3D0 | screen background |
| card | #FFF8EC | cards, inputs, floating action bar |
| tan | #E9CF9E | text on green (subtitles, location) |
| rust (CTA) | #A24F35 (Details/MakeOffer use #A34F35) | main buttons, Filters button. Text on it is white. |
| rustText | #8F4430 (home uses #8A4A33) | location text, small caps labels |
| diamond | #7A8A58 | diamond strip under the green header |
| border | #D9C7A6 | card borders |
| divider | #E3D5BC / #F0E5D0 | lines inside cards |
| segmentBg | #E0D0B5 | List/Map switch background |
| textMain | #1F2A24 (detail screens use #233F32) | body text |
| textMuted | #5E5A4E / #5E5748 | secondary text, placeholders |
| textBody | #3F4A42 / #3B3A30 | descriptions, spec rows |
| navInactive | #D8D2BF | inactive nav icons and labels |
| badgeDot | #F0A47F | unread dots |
| badge green | bg #EDF3EC or #E4EBD6, text #346538 or #2F5A2E | "Owner · No commission", "Verified" |
| badge blue | bg #E1F3FE, text #1F6C9F | "Digital contract" |
| badge amber | bg #FBF3DB, text #956400 | "Basic listing" |
| secondary button | bg #DBDCC7, border #B9BC9A, text #233F32 | "Message owner" |
| action bar shadow | #BFAE92 | 0 5px 0 under the floating bar |

Unify near-duplicates (e.g. the two rust and two text greens) into one token each when building the theme, and tell the owner.

## Type
- English: DM Sans (400, 500, 600, 700).
- Arabic: IBM Plex Sans Arabic (400, 500, 600, 700).
- Sizes seen: hero 28-30 (500-600), price 32 / 24 (700), section heading 18 (700), card title 16-17 (600-700), body 15, small 14, chips and badges 12-13 (600), nav labels 12.

## Shape and spacing
- Screen side padding 20. Card radius 20-22. Inputs radius 14-16, height 48-56. Buttons radius 14 (small) or 26 (pill, height 52).
- Minimum touch size 44. Icon buttons 44 round.
- Floating bottom nav: 16 side margin, 24 from bottom, height 68, radius 28, green. Floating action bar: 16 side margin, 20 from bottom, radius 28, card color.
- Diamond strip: 10 high repeating diamond pattern (#7A8A58) at the bottom of green headers.
- Icons: outline style, 1.8 to 2 stroke, round caps.
- Listing images are placeholders: arches in tan, brown and green shades on a sand block.

## Screens (file → purpose)
Home, Details, MakeOffer, Owner (owner reviews offer), Counter (counter-offer received), Verify (identity), Review (contract), Sign (code entry), Signed (done), Rentals (my rentals). Each has an `-ar` right-to-left version.
