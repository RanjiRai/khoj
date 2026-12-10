# Khoj – UI/UX Design Documentation

## Overview

This directory contains the UI/UX design documentation and exported screen designs for **Khoj**, a Flutter-based application designed to connect buyers with building material suppliers.

The interface was initially designed and organised in Figma as a clickable prototype before implementation in Flutter. The Flutter application follows the established Figma designs, maintaining consistency in layout, colour schemes, typography, and interface wording.

## Designer

**Niraj Neupane** – Supplier Portal and Visual Design

**Figma Prototype:** Add the Figma share link here.

## Designed Screens

The following screens were designed in Figma and exported as PNG images using the 1x export setting.

| File | Description |
|---|---|
| `01-welcome.png` | Welcome screen with English and Nepali language selection. |
| `02-login.png` | Login screen with Buyer and Supplier role selection. |
| `03-home.png` | Buyer home screen featuring search, industry categories, and supplier listings. |
| `04-material-suppliers.png` | Material comparison screen displaying supplier prices, distances, and stock availability, with Nearest and Cheapest sorting options. |
| `05-supplier-profile.png` | Supplier profile displaying verification status and business contact information. |
| `06-send-enquiry.png` | Enquiry form allowing buyers to contact suppliers. |
| `07-supplier-dashboard.png` | Supplier portal dashboard displaying key business information and management options. |
| `08-supplier-reply.png` | Supplier response screen showing quoted prices, delivery information, and transportation details. |

## Design Principles and Decisions

The interface was developed around the following design principles:

### 1. Comparison-Focused Experience
Buyers can compare multiple suppliers for the same building material on a single screen. Price, distance, and stock availability are presented together to simplify purchasing decisions and reduce the need to contact multiple suppliers individually.

### 2. Bilingual Accessibility
The application supports both English and Nepali (Devanagari). Language selection is available on the welcome screen and through the home screen header to make the application accessible to a wider range of users.

### 3. Trust and Transparency
Supplier profiles include verification indicators, business contact numbers, and response-time information. These elements help buyers assess supplier credibility before sending an enquiry.

### 4. Clear Status Indicators
Important information is communicated through descriptive text rather than colour alone. Labels such as **In Stock**, **Low Stock**, **Verified**, and **Pending** help users understand statuses, including those with colour-vision deficiencies.

### 5. Accessible Touch Targets
Primary buttons use full-width layouts and a minimum height of 48 pixels to provide comfortable interaction, particularly for users accessing the application in construction-site environments.

### 6. Simplified Supplier Dashboard
The supplier portal focuses on essential information and actions. The dashboard highlights three key indicators:

- Published listings
- New enquiries
- Out-of-stock items

It also provides two primary actions: **Add Listing** and **All Enquiries**, keeping supplier management straightforward and easy to navigate.

## Related Design Documentation

For additional information about the visual design specifications, refer to:

- [Colours and Fonts](colours-and-fonts.md) – Colour palette and typography specifications.

## Export Information

- **Design Tool:** Figma
- **Export Format:** PNG
- **Export Scale:** 1x
- **Design Approach:** Clickable prototype followed by Flutter implementation

---

*This documentation describes the UI/UX design structure, screen specifications, and visual design decisions for the Khoj application.*