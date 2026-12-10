# Supplier portal tests

**Tested by:** Niraj Neupane (supplier portal)
**Device:** Android phone over USB, debug build, local API server with test data
**Account:** orders@himalayansteels.com.np (verified supplier, Himalayan Steels)

| # | Test | Steps | Expected | Result |
|---|---|---|---|---|
| 1 | Supplier log-in | Log in screen → Supplier → email and password | Opens the supplier dashboard, not the buyer app | Pass |
| 2 | Wrong role | Log in as a buyer with the Supplier switch on | Refused with a clear message | Pass |
| 3 | Dashboard numbers | Open Dashboard | 3 published listings, new enquiry count matches the Enquiries tab | Pass |
| 4 | Verified banner | Open Dashboard | "Verified by Khoj" banner shown | Pass |
| 5 | My listings | Listings tab | Only Himalayan Steels' 3 listings shown, with price, stock and status | Pass |
| 6 | Add listing | Add listing → fill name, price, unit, stock → Publish | New listing appears in My listings and in the buyer app | Pass |
| 7 | Required fields | Add listing → leave name or price empty → Publish | Field error shown, nothing saved | Pass |
| 8 | Change stock | Listing menu → mark Low stock | Buyer app shows "Low stock" | Pass |
| 9 | Unpublish | Listing menu → Unpublish | Listing hidden from buyers, still visible to the supplier | Pass |
| 10 | New enquiry arrives | Buyer sends an enquiry for TMT Steel Rod 12mm | Appears on Dashboard and Enquiries with a NEW label and badge | Pass |
| 11 | Filter enquiries | Enquiries → All / New / Replied / Closed | Counts and lists match the status | Pass |
| 12 | Reply with a quote | Open enquiry → enter price, delivery days, transport cost, message → Send quote | Buyer sees the quote and status "Replied" | Pass |
| 13 | Reply validation | Enter a letter in the price field, or a message under 5 characters | Error shown under the field, reply not sent | Pass |
| 14 | Requested quantity | Open the reply form | Buyer's requested quantity shown under their message | Pass |
| 15 | Button label | Type a price in the reply form | Button changes from "Send reply" to "Send quote" | Pass |
| 16 | Chat | Send a message in the enquiry conversation | Buyer sees it within a few seconds | Pass |
| 17 | Nepali | Switch language to Nepali | Supplier portal labels shown in Nepali | Pass |
| 18 | Privacy | Try to open another supplier's enquiry or listing | Refused (not found) | Pass |

## Problems found and changes made

- The reply button did not change to "Send quote" while typing a price, because the screen did not rebuild. Fixed by listening to the price field (`lib/screens/supplier/enquiries_screen.dart`).
- Suppliers had to go back to see how much the buyer asked for. The requested quantity is now shown on the reply form.
