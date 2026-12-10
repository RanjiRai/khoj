# Khoj – Colour Palette and Typography Guidelines

## 1. Design Identity: The Mato Palette

The visual identity of **Khoj** is built around the *Mato* (माटो) colour palette. The word *Mato* means soil in Nepali.

The palette draws inspiration from the natural, warm earth tones associated with building materials and the local environment of Nepal. It provides a consistent visual identity while maintaining readability, accessibility, and a familiar user experience.

The colour values documented below are implemented in:

`lib/core/theme.dart`

The application uses the `K` class to define and manage its design constants.

## 2. Colour Palette

Khoj supports both light and dark themes. Each colour has a corresponding value to maintain visual consistency across different display modes.

### 2.1 Primary and Supporting Colours

| Colour Name | Light Mode | Dark Mode | Purpose |
|---|---|---|---|
| `cream` | `#FBF7F1` | `#17110E` | Main page background |
| `surface` | `#FFFFFF` | `#231A16` | Cards and input fields |
| `ink` | `#2A1E17` | `#F3EBE1` | Headings, primary text, and dark buttons |
| `body` | `#4A3B30` | `#D9CBBE` | Paragraph and body text |
| `muted` | `#6B5A4E` | `#BFAE9F` | Hints and secondary text |
| `crimson` | `#A3122A` | `#D9455E` | Primary buttons, prices, and selected tabs |
| `crimsonSoft` | `#F6E3E3` | `#3A1F24` | Selected chips and avatar backgrounds |
| `ochre` | `#C9822B` | `#E2A54E` | Accent colour, Nepali Khoj logo text, and New labels |
| `green` | `#1E6B3A` | `#7FD19B` | Verified, In Stock, and Replied indicators |
| `greenSoft` | `#E3F1E7` | `#1F3A27` | Verified badge backgrounds |
| `blue` | `#1F4E8C` | `#8DB8EA` | Sent status indicators |
| `error` | `#B42318` | `#F08A7E` | Error messages and Out of Stock indicators |
| `line` | `#EFE5DA` | `#3A2D26` | Card borders and dividers |

### 2.2 Colour Usage

The palette assigns specific roles to each colour to maintain consistency throughout the application.

- **Background colours:** Cream and surface provide a warm, clean foundation for application screens.
- **Text colours:** Ink, body, and muted establish a clear visual hierarchy between headings, paragraphs, and supporting information.
- **Primary interaction colour:** Crimson highlights important actions, selected tabs, and product prices.
- **Accent colour:** Ochre provides additional visual emphasis for branding and new-item indicators.
- **Status colours:** Green, blue, and error communicate verification, enquiry progress, and stock availability.
- **Supporting colours:** Soft colour variations distinguish selected components and highlighted information.

## 3. Accessibility and Colour Contrast

Khoj considers readability and accessibility when selecting its colour combinations.

The documented contrast ratios are based on WCAG 2.1 contrast guidelines.

| Colour Combination | Contrast Ratio | Accessibility Result |
|---|---:|---|
| Ink on Cream | 15.2:1 | Pass |
| White on Crimson | 7.8:1 | Pass |
| Muted on Cream | 6.2:1 | Pass |

All three documented combinations exceed the WCAG 2.1 Level AA minimum contrast requirement of 4.5:1 for normal-sized text.

In addition, important application statuses are communicated through descriptive text labels rather than colour alone. This helps users understand information without depending entirely on colour differences.

## 4. Typography

### 4.1 Primary Typeface: Mukta

**Mukta**, provided through Google Fonts, is used throughout the Khoj application.

The typeface supports both Latin and Devanagari scripts, allowing English and Nepali text to maintain a consistent visual appearance.

Using a single typeface across both languages helps establish a unified interface and improves visual consistency.

### 4.2 Typography Scale

The application's typography styles are defined using the `T.` constants in the codebase.

| Style | Font Size | Font Weight | Usage |
|---|---:|---|---|
| `h1` | 28 px | ExtraBold (800) | Main page titles, e.g. "What do you need today?" |
| `h2` | 19 px | ExtraBold | Section headings, e.g. "Browse industries" |
| `h3` | 16 px | ExtraBold | Card headings and titles |
| `body` | 15 px | Regular | General paragraphs and descriptions |
| `price` | 17 px | ExtraBold, Crimson | Product prices, e.g. "NPR 98–105 /kg" |
| `small` | 13 px | Regular | Locations and dates |
| `tiny` | 12 px | Regular | Supporting text and field hints |
| `label` | 12 px | ExtraBold, Spaced | Interface labels such as "LOG IN AS" |

### 4.3 Typography Design Considerations

The typography system follows a consistent hierarchy:

- **Headings:** Larger, bold text establishes clear page and section titles.
- **Body content:** Regular-weight text improves readability for descriptions and longer content.
- **Prices:** Bold crimson text makes important purchasing information easy to identify.
- **Supporting text:** Smaller font sizes are used for secondary information, dates, and hints.
- **Labels:** Bold, spaced typography distinguishes form labels and interface categories.

## 5. Shapes and Component Styling

Khoj uses consistent component shapes and subtle visual effects to maintain a clean and approachable interface.

### 5.1 Corner Radius

Cards, buttons, and input fields use corner radii ranging from **12 px to 18 px**.

These values are managed through the `K.r12` to `K.r18` constants in the theme configuration.

### 5.2 Shadows

Soft shadows are applied selectively to raised interface components, such as category tiles.

The purpose is to provide subtle visual separation between interactive elements and the background without making the interface appear visually crowded.

### 5.3 Theme Support

The application supports three theme preferences:

- **Light Theme:** Uses the warm Mato palette with cream backgrounds and dark text.
- **Dark Theme:** Uses darker earth-inspired backgrounds with appropriately adjusted text and accent colours.
- **System Theme:** Automatically follows the device's current appearance preference.

The admin web portal remains in light mode.

## 6. Implementation Reference

The visual design specifications are implemented through shared theme constants and typography definitions.

| Component | Implementation Reference |
|---|---|
| Colour palette | `lib/core/theme.dart` |
| Colour constants | `K` class |
| Typography styles | `T.` constants |
| Corner radius | `K.r12` to `K.r18` |
| Typeface | Mukta (Google Fonts) |
| Theme modes | Light, Dark, and System |

These shared definitions help maintain consistency across the application and make future visual updates easier to manage.

---

*This document defines the colour palette, typography system, accessibility considerations, and component styling guidelines used in the Khoj application.*