# Khoj API server

```
Flutter app ──(Firebase login token)──▶ this server ──▶ PostgreSQL (database "khoj")
```

Logins stay in Firebase Authentication. This server checks each request's Firebase
token, then reads and writes PostgreSQL. The old `firestore.rules` permissions now
live in the route files.

## Run it (Windows, Command Prompt)

```
cd C:\Projects\khoj\server
npm install
copy .env.example .env
notepad .env          (put your PostgreSQL password after PGPASSWORD=, save)
npm start
```

Open http://localhost:8080/health. You should see `{"ok":true,"database":"connected"}`.
Keep that window open while you use the app. Press Ctrl + C to stop the server.

## Run the app on a real Android phone (USB)

1. On the phone: **Settings → About phone → tap Build number 7 times**, then
   **Developer options → USB debugging ON**. Connect the USB cable and allow the computer.
2. Start this server (`npm start`), then in PowerShell:

```
cd C:\Users\<you>\AppData\Local\Android\Sdk\platform-tools
.\adb devices                       (the phone should show as "device")
.\adb reverse tcp:8080 tcp:8080     (phone's localhost:8080 → this laptop)
```

3. From the project folder:

```
flutter run -d <phone-id> --dart-define=API_URL=http://localhost:8080
```

`adb reverse` must be run again each time the cable is reconnected. If the emulator is
also open, add `-s <phone-id>` to the adb command. The Android emulator does not need
this step: it reaches the laptop at `http://10.0.2.2:8080`.

## Troubleshooting

| Problem | Fix |
|---|---|
| `npm start` says "Could not connect to PostgreSQL" | PostgreSQL is not running, or `PGPASSWORD`/`PGDATABASE` in `.env` is wrong |
| `password authentication failed` | Fix `PGPASSWORD` in `.env`, then restart with `npm start` |
| `database "khoj" does not exist` | Create it in pgAdmin, then run `khoj_database.sql` |
| `EADDRINUSE :8080` | The server is already running in another window; close it or change `PORT` |
| App says "Can't reach the server" on the phone | Run `adb reverse tcp:8080 tcp:8080` again and check `/health` in the laptop browser |
| `401` on every request | The Firebase project in `.env` (`FIREBASE_PROJECT_ID`) must match the app's project |

## Files

| File | What it does |
|---|---|
| `src/index.js` | starts the server, error messages |
| `src/auth.js` | checks the Firebase token, loads the user's profile, links test accounts |
| `src/shape.js` | turns database rows into the JSON the app reads |
| `src/routes/account.js` | profile, photo, addresses, saved, notifications, support |
| `src/routes/catalog.js` | categories, listings, search, suppliers, reviews, photos |
| `src/routes/enquiries.js` | enquiries, quotes, accept, conversation |
| `src/routes/supplier.js` | supplier portal: business, listings, logo/cover, documents |
| `src/routes/admin.js` | admin portal: dashboard, verification, moderation, categories, users, reports, settings |

## API routes (all start with /api and need `Authorization: Bearer <Firebase ID token>`, except /api/settings)

**Account:** `GET /me` · `POST /me/buyer` · `POST /me/supplier` · `PATCH /me` · `DELETE /me` ·
`PUT /me/photo` · `GET /users/:uid/photo` · `GET|POST /me/addresses` · `PUT|DELETE /me/addresses/:id` ·
`GET /me/saved?type=` · `PUT|DELETE /me/saved/:type/:refId` · `GET /me/notifications` ·
`GET /me/notifications/unread` · `POST /me/notifications/read-all` · `POST /me/notifications/:id/read` ·
`DELETE /me/notifications/:id` · `POST /support` · `GET /settings`

**Browse:** `GET /categories` · `GET /categories/:id` · `GET /listings?category=&material=&supplier=&limit=` ·
`GET /listings/search?q=` · `GET /listings/:id` · `GET /listings/:id/photos/:slot` · `GET /suppliers` ·
`GET /suppliers/:id` · `GET /suppliers/:id/media/:kind` · `GET /suppliers/:id/documents` ·
`GET /suppliers/:id/reviews` · `GET|PUT /suppliers/:id/reviews/mine` · `DELETE /suppliers/:id/reviews/:buyerUid` (admin)

**Enquiries:** `POST /enquiries` · `GET /me/enquiries` · `GET /my/supplier/enquiries` · `GET /enquiries/:id` ·
`POST /enquiries/:id/open|reply|close|accept` · `GET|POST /enquiries/:id/messages`

**Supplier portal:** `GET|PATCH /my/supplier` · `PUT /my/supplier/media/:kind` · `PUT /my/supplier/documents` ·
`GET|POST /my/listings` · `PUT|PATCH|DELETE /my/listings/:id`

**Admin:** `GET /admin/counts` · `GET /admin/suppliers` · `POST /admin/suppliers/:id/verification` ·
`GET /admin/suppliers/:id/log` · `POST /admin/suppliers/:id/notes` · `GET /admin/listings?supplier=` ·
`POST /admin/listings/:id/hide|restore` · `GET|POST /admin/categories` · `PUT|DELETE /admin/categories/:id` ·
`GET /admin/users` · `GET /admin/users/:uid/enquiry-count` · `GET /admin/enquiries?limit=&since=` ·
`DELETE /admin/enquiries/:id` · `GET /admin/support` · `PATCH /admin/support/:id` · `PATCH /admin/settings`

Photos are sent as base64 inside JSON (`{"bytes": "..."}`) and come back as normal image files.
