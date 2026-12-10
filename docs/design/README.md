# Khoj design (Figma)

**Designer:** Niraj Neupane (supplier portal and visual design)
**Figma prototype:** PASTE-FIGMA-SHARE-LINK-HERE

The screens were designed and linked as a clickable prototype in Figma before they were built
in Flutter. The Flutter screens follow the Figma frames: same layout, colours, font and wording.

## Screens in this folder

Exported from Figma (File → Export, PNG, 1x):

| File | Screen |
|---|---|
| `01-welcome.png` | Welcome with English / Nepali choice |
| `02-login.png` | Log in with Buyer / Supplier switch |
| `03-home.png` | Buyer home: search, industries, suppliers |
| `04-material-suppliers.png` | One material compared across suppliers (Nearest / Cheapest) |
| `05-supplier-profile.png` | Supplier profile with Verified badge and phone |
| `06-send-enquiry.png` | Enquiry form |
| `07-supplier-dashboard.png` | Supplier portal dashboard |
| `08-supplier-reply.png` | Supplier reply with quoted price, delivery and transport |

## Design decisions

- **Compare first:** one material shows every supplier's price, distance and stock on one screen, because buyers in Nepal usually phone several shops to compare.
- **Bilingual:** every screen works in English and Nepali (Devanagari). The language switch is on the welcome screen and the home header.
- **Trust signals:** a Verified badge, business phone and reply time are shown before the buyer sends an enquiry.
- **Status in words, not only colour:** "In stock", "Low stock", "Verified", "Pending", so the meaning is clear for colour-blind users.
- **Big tap targets:** main buttons are full-width and at least 48 px high for use on a building site.
- **Supplier portal kept simple:** dashboard shows only three numbers (published listings, new enquiries, out of stock) and two main actions (Add listing, All enquiries).

Colours and fonts: see [colours-and-fonts.md](../../../../Users/ASUS/Downloads/colours-and-fonts.md).
