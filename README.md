# Khoj (खोज) — Stage 1

Multi-industry material sourcing marketplace for Nepal.
Flutter (Android + iOS + web) · Firebase Authentication (logins) · **PostgreSQL** (all data) through the
Khoj API server in `server/` (Node.js).

```
Flutter app ──(Firebase login token)──▶ server/ (Node.js, port 8080) ──▶ PostgreSQL database "khoj"
```

**Stage 1 contains:** splash, welcome (EN/नेपाली), onboarding, log in (email + Google, Buyer/Supplier switch),
create buyer account, forgot password, choose location, home, categories, category detail, browse suppliers,
search with filters and sorting, material details, suppliers for a material, supplier profile with
**business phone + Call**, send enquiry, enquiry sent, my enquiries, enquiry tracking, profile, log out.
Plus the PostgreSQL tables + test data (`khoj_database.sql`) and the API server (`server/`).

Stage 2 adds the supplier portal. Stage 3 adds the admin web portal and the remaining buyer screens.

---

## Setup — do these once, in order

Open **Command Prompt** for every step.

### Step 1 — Put the project in place
Unzip this folder to `C:\Projects\khoj` (any folder without special characters is fine), then:
```
cd C:\Projects\khoj
```

### Step 2 — Add the Android, iOS and web folders
```
flutter create --org com.khojnepal --project-name khoj --platforms android,ios,web .
```
(The dot at the end matters. This adds the platform folders and keeps every file that's already here.)

### Step 3 — Download the packages
```
flutter pub get
```

### Step 4 — Connect the app to your Firebase project
```
flutterfire configure --project=khoj-nepal --platforms=android,ios,web
```
If it asks to overwrite `lib/firebase_options.dart`, answer **yes**.
This registers the Android/iOS/web apps in Firebase and writes their config files.

### Step 5 — Check the code
```
flutter analyze
```
Send the result to Claude if it shows any **error** (warnings/info are fine).

### Step 6 — Create the PostgreSQL database
1. pgAdmin → PostgreSQL 18 → right-click **Databases** → **Create → Database…** → name `khoj` → Save.
2. Select **khoj** → **Tools → Query Tool** → 📂 open `khoj_database.sql` → **F5**.
   You should see: users 5 · categories 8 · suppliers 12 · listings 23 · enquiries 3.
   ⚠️ Running it again deletes all data and puts the test data back.

### Step 7 — Start the API server (keep this window open while you use the app)
```
cd server
npm install
copy .env.example .env
notepad .env
npm start
```
In Notepad put your PostgreSQL password after `PGPASSWORD=` and save. Check http://localhost:8080/health
shows `{"ok":true,"database":"connected"}`. The test logins below already exist in Firebase Auth
(created earlier by `tool/seed/seed.js`); the first time each one logs in, the server links it to its
PostgreSQL profile automatically.

### Step 8 — Google sign-in on Android (SHA-1)
```
cd android
gradlew signingReport
cd ..
```
Copy the **SHA1** line under `Variant: debug`. Then Firebase console → ⚙ Project settings → **Your apps** →
the Android app → **Add fingerprint** → paste → Save. Then run Step 4 again so the config file is refreshed.

### Step 9 — Run
Make sure the API server is running (Step 7). Start an Android emulator (Android Studio → Device Manager → ▶), then:
```
flutter run
```
Quick test in the browser: `flutter run -d chrome`

The app finds the server at `http://10.0.2.2:8080` on the Android emulator and `http://localhost:8080`
in Chrome / the iOS simulator. **On a real phone** (same Wi-Fi as the laptop), find the laptop's IP with
`ipconfig` (IPv4 Address, e.g. 192.168.1.20) and run:
```
flutter run --dart-define=API_URL=http://192.168.1.20:8080
```
(Allow Node.js through Windows Firewall when Windows asks.)

---

## Test logins (password for all: `Khoj@2026`)

| Role | Email | What you'll see in Stage 1 |
|---|---|---|
| Buyer | sunita@example.com | Full buyer app, 2 existing enquiries (one replied) |
| Buyer | bikash@example.com | Buyer app, 1 enquiry |
| Supplier (verified) | orders@himalayansteels.com.np | “Supplier portal — Stage 2” screen |
| Supplier (pending) | ramesh@everesthw.com.np | “Supplier portal — Stage 2” screen |
| Admin | admin@khoj.com.np | “Admin portal — Stage 3” screen |

Or create a new buyer account in the app, or use **Continue with Google**.

## Things to try
1. Welcome → switch **EN / ने** → Get started → onboarding → Log in.
2. Log in as Sunita with the **Buyer** switch. Try the **Supplier** switch with Sunita’s email — you get a clear message.
3. Choose a location → Home → tap **Construction** → **TMT Steel Rod 12mm** → see all 6 suppliers, sort by Cheapest.
4. Open a supplier → **Business phone** → Call opens the dialer.
5. Search “tmt” → filters (Verified only, Within 10 km) → open a result → **Send enquiry**.
6. Enquiries tab → open the Himalayan Steels enquiry → see the supplier’s reply and quote.

## Project structure
```
lib/
  main.dart                 app start, Firebase init
  core/   theme.dart (colours, Mukta), strings.dart (EN/NE), app_state.dart, geo.dart, router.dart
  models/ models.dart       AppUser, MatCategory, Listing, Supplier, Enquiry
  services/ auth_service.dart (log in, Google, sign up, reset) · db.dart, account_db.dart, extras_db.dart, admin_db.dart (API calls)
  widgets/ common.dart (buttons, fields, badges, role & language switch) · listing_tile.dart
  screens/ start/ auth/ buyer/
  core/api.dart             talks to the API server (adds the Firebase login token, live refresh)
assets/images/              logo, category photos, material photos
khoj_database.sql           PostgreSQL tables + test data (run in pgAdmin)
server/                     Khoj API server (Node.js + Express + PostgreSQL) — see server/README.md
tool/seed/seed.js           creates the test logins in Firebase Auth (already done)
firestore.rules, firestore.indexes.json   old Firestore setup (no longer used)
```

## PostgreSQL data (main tables)
| Table | Contents |
|---|---|
| `users` | name, email, phone, **role** (buyer / supplier / admin), city, supplierId (suppliers) |
| `suppliers` | business name, contact person, **businessPhone**, area, city, geo, verification (pending / verified / suspended) |
| `categories` | nameEn, nameNe, image, order |
| `listings` | supplier info, categoryId, materialKey, name, grade, unit, price / priceMax (null = request a quote), stock, published, hidden |
| `enquiries` | buyer, supplier, listing, quantity, message, status (sent → opened → replied → closed), lastReply, quotePrice |

Also: `enquiry_messages`, `reviews`, `addresses`, `saved_items`, `notifications`, `support_messages`,
`app_settings`, and photo tables (`user_photos`, `supplier_media`, `listing_photos`, `supplier_documents`).

**Permissions (checked by the API server):** buyers read only published, visible listings and only their own enquiries; suppliers
can only touch their own business and listings; new suppliers always start as *pending*; only admins can
verify suppliers, hide listings or edit categories; nobody can make themselves an admin from the app.

## Common problems
| Problem | Fix |
|---|---|
| App shows “Khoj needs Firebase setup” | Run Step 4 (`flutterfire configure`). |
| “Can’t reach the Khoj server” | Start the server (Step 7: `cd server` → `npm start`). On a real phone use `--dart-define=API_URL=…`. |
| Server says “Could not connect to PostgreSQL” | Check `PGPASSWORD` in `server\.env`, and that PostgreSQL 18 is running. |
| “No Khoj profile found” | That login has no row in `users` yet (e.g. made while the app used Firestore). Create a new account, or re-run `khoj_database.sql` for the test accounts. |
| Home is empty | Run Step 6 (`khoj_database.sql`) in pgAdmin. |
| Google sign-in fails on Android | Do Step 8 (SHA-1), then Step 4 again. |
| `minSdkVersion` error | In `android/app/build.gradle.kts` set `minSdk = 23`. |
| `'flutterfire' is not recognized` | Add `%LOCALAPPDATA%\Pub\Cache\bin` to Path, open a new Command Prompt. |

## iOS (needs a Mac with Xcode)
On a Mac: run Steps 1–4, then `cd ios && pod install && cd ..`, then `flutter run`.
For Google sign-in on iOS, add the URL scheme Firebase shows in the console (Project settings → your iOS app)
to `ios/Runner/Info.plist` under `CFBundleURLTypes`.
