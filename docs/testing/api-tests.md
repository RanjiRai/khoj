# API and database tests

**Tested by:** Ranjit Rai (backend and database)
**Result:** 96 of 96 checks passed · `flutter analyze`: 0 errors

## How the tests were run

- An automated end-to-end script called every API route on a running copy of the Node.js server,
  connected to a real PostgreSQL 18 database loaded from `khoj_database.sql`.
- Firebase token checking was replaced by a test checker, so each test user (buyer, second buyer,
  verified supplier, pending supplier, admin, new users) could be simulated without real log-ins.
- Every check compares the HTTP status code and the returned JSON with the expected result.
- The database script was run again before each test run, so every run started from the same test data.

## What was checked

| Area | Example checks | Result |
|---|---|---|
| Server and log-in | `/health` works, public settings readable without log-in, no token → 401, first log-in links the test account to the Firebase uid and moves its enquiries | Pass |
| Catalogue | 8 categories, 6 suppliers for TMT Steel Rod 12mm, listing JSON shape, "fresh stock" limit | Pass |
| Search | "tmt", two-word search, Nepali search, prefix search ("tm" finds "TMT") | Pass |
| Suppliers | Supplier list and profile, registration documents hidden from buyers | Pass |
| Enquiry flow | Create → supplier notified → open → reply with quote → buyer notified → accept | Pass |
| Enquiry permissions | Another buyer or another supplier cannot read the enquiry (404), buyer cannot reply, supplier cannot accept | Pass |
| Chat | Buyer and supplier messages appear in order, other users cannot read the thread | Pass |
| Reviews | Review only allowed after a reply, update own review, rating view recalculates | Pass |
| Profile | Role cannot be changed from the app, profile photo upload / view / remove, photo too big → rejected | Pass |
| Addresses | Add addresses, only one default at a time, cannot delete another user's address | Pass |
| Saved and support | Save / list saved items, send support message, mark all notifications read | Pass |
| Sign-up | New buyer, new supplier starts as "pending" | Pass |
| Supplier portal | Create / edit / unpublish listing, photo upload, drafts hidden from buyers, other suppliers cannot edit, business name change shows on listings straight away | Pass |
| Admin | Non-admins refused (403), counts, verify / suspend / unsuspend (suspension hides all listings, unsuspend restores them), hide listing, admin log, categories (duplicate id refused, category in use cannot be deleted), users, support inbox, settings | Pass |
| Account deletion | Buyer can delete their account and their enquiries are removed (cascade); a supplier cannot delete their own account | Pass |

## Other tests

| Test | Result |
|---|---|
| Five log-ins of the same new account at the same moment | All succeeded after fixing a race condition in `server/src/auth.js` (re-read the user if another request linked it first) |
| `khoj_database.sql` run twice in a row | Same result both times (script is safe to re-run) |
| Invalid rows (rating 6, unknown stock status, second default address) | Refused by CHECK constraints and the partial unique index |
| Real Android phone over USB (`adb reverse`) | Buyer and supplier flows worked; category tile overflow on Home found and fixed |

## Bugs found and fixed

1. **Race condition on first log-in:** two requests could both try to link the same test account. Fixed by re-reading the user after a failed claim.
2. **Live updates lost after leaving Firestore:** replaced with `Api.watch()` polling (every 4 s for enquiries, chat and notifications), which only redraws when the data changes.
3. **Category tile overflow on a real phone:** the tile was rebuilt with an `Expanded` image and a one-line label (`lib/screens/buyer/home_screen.dart`).
