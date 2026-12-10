# API and Database Tests

**Tested by:** Ranjit Rai (Backend and Database)  
**Test Results:** 96 of 96 checks passed  
**Flutter Analyze:** 0 errors

## How the Tests Were Run

- An automated end-to-end script tested every API route against a running Node.js server connected to a PostgreSQL 18 database populated using `khoj_database.sql`.
- Firebase token verification was replaced with a test checker to simulate different users, including buyers, verified and pending suppliers, admins, and newly registered users.
- Each test verified the HTTP status code and returned JSON against the expected result.
- The database setup script was executed before each test run to ensure consistent test data.

## What Was Tested

| Area | Example Checks | Result |
|---|---|---|
| Server and Login | Health check, public settings, authentication, first-time account linking | Pass |
| Catalogue | Categories, supplier listings, product details, fresh stock limits | Pass |
| Search | Keyword, multi-word, Nepali, and prefix searches | Pass |
| Suppliers | Supplier lists, profiles, and document privacy | Pass |
| Enquiry Flow | Create enquiry, notifications, replies, quotations, and acceptance | Pass |
| Enquiry Permissions | Buyer and supplier access restrictions | Pass |
| Chat | Message ordering and conversation access permissions | Pass |
| Reviews | Review eligibility, updates, and rating recalculation | Pass |
| Profile | Role protection and profile photo upload, viewing, and removal | Pass |
| Addresses | Address management and default address restrictions | Pass |
| Saved Items and Support | Saved listings, support messages, and notifications | Pass |
| Sign-up | Buyer and supplier registration with pending status | Pass |
| Supplier Portal | Listing creation, editing, publishing, photo uploads, and ownership restrictions | Pass |
| Admin | Access control, user management, supplier verification, listings, categories, support, and settings | Pass |
| Account Deletion | Buyer account deletion and enquiry cleanup; supplier deletion restrictions | Pass |

## Additional Tests

| Test | Result |
|---|---|
| Five simultaneous first-time logins for the same account | Pass |
| Running `khoj_database.sql` twice consecutively | Pass |
| Invalid database entries (rating 6, unknown stock status, duplicate default address) | Rejected |
| Real Android device testing over USB using `adb reverse` | Pass |

## Bugs Found and Fixed

1. **First-login Race Condition:** Fixed an issue where simultaneous login requests could attempt to link the same account. The server now re-reads the user if another request links the account first.
2. **Live Updates:** Replaced Firestore dependencies with `Api.watch()` polling every 4 seconds for enquiries, chats, and notifications. The UI only updates when data changes.
3. **Category Tile Overflow:** Fixed a layout issue discovered on a real Android phone by updating the category tile in `lib/screens/buyer/home_screen.dart` with an `Expanded` image and a single-line label.

## Final Result

**All 96 API and database checks passed successfully, with 0 Flutter analysis errors.**