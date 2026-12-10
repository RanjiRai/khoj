# Colours and fonts – the "Mato" palette

*Mato* (माटो) means soil. Warm earth colours suit building materials and feel local to Nepal.
The values below are the ones used in the app (`lib/core/theme.dart`, class `K`).

## Main colours

| Name in code | Light mode | Dark mode | Used for |
|---|---|---|---|
| `cream` | `#FBF7F1` | `#17110E` | Page background |
| `surface` | `#FFFFFF` | `#231A16` | Cards and input fields |
| `ink` | `#2A1E17` | `#F3EBE1` | Headings, main text, dark buttons |
| `body` | `#4A3B30` | `#D9CBBE` | Paragraph text |
| `muted` | `#6B5A4E` | `#BFAE9F` | Hints, small text |
| `crimson` | `#A3122A` | `#D9455E` | Primary buttons, prices, selected tab |
| `crimsonSoft` | `#F6E3E3` | `#3A1F24` | Selected chips, avatar backgrounds |
| `ochre` | `#C9822B` | `#E2A54E` | Accent, "Khoj" Nepali logo text, "New" label |
| `green` | `#1E6B3A` | `#7FD19B` | Verified, In stock, Replied |
| `greenSoft` | `#E3F1E7` | `#1F3A27` | Verified badge background |
| `blue` | `#1F4E8C` | `#8DB8EA` | "Sent" status |
| `error` | `#B42318` | `#F08A7E` | Error messages, Out of stock |
| `line` | `#EFE5DA` | `#3A2D26` | Card borders and dividers |

Contrast (WCAG 2.1): ink on cream 15.2 : 1, white on crimson 7.8 : 1, muted on cream 6.2 : 1 – all pass level AA (4.5 : 1) for normal text.

## Font

**Mukta** (Google Fonts) is used for all text. It has both Latin and Devanagari letters,
so English and Nepali look like one design instead of two different fonts.

| Style (`T.` in code) | Size | Weight | Used for |
|---|---|---|---|
| `h1` | 28 | ExtraBold (800) | Page titles, e.g. "What do you need today?" |
| `h2` | 19 | ExtraBold | Section titles, e.g. "Browse industries" |
| `h3` | 16 | ExtraBold | Card titles |
| `body` | 15 | Regular | Paragraphs |
| `price` | 17 | ExtraBold, crimson | Prices, e.g. "NPR 98–105 /kg" |
| `small` | 13 | Regular | Locations, dates |
| `tiny` | 12 | Regular | Helper text under fields |
| `label` | 12 | ExtraBold, spaced | Labels such as "LOG IN AS" |

## Shapes

- Corner radius 12–18 px on cards, buttons and fields (`K.r12` … `K.r18`).
- Soft shadows only on raised items such as category tiles.
- Light, dark and system themes are supported; the admin web portal stays light.
