# Khoj API Server

## Architecture

```text
Flutter App ──(Firebase Authentication Token)──▶ Node.js API Server ──▶ PostgreSQL (database: khoj)
```

User authentication is handled by Firebase Authentication. This server verifies Firebase ID tokens for incoming requests and then reads and writes data in PostgreSQL.

The permissions previously handled by `firestore.rules` are now implemented in the API route files.

## Run the Server (Windows)

Open Command Prompt or PowerShell and execute:

```powershell
cd C:\Projects\khoj\server
npm install
copy .env.example .env
notepad .env
```

Add your PostgreSQL password after `PGPASSWORD=` in the `.env` file and save it.

Start the server:

```powershell
npm start
```

Open the following URL in your browser:

http://localhost:8080/health

Expected response:

```json
{"ok":true,"database":"connected"}
```

Keep the terminal window open while using the app. Press `Ctrl + C` to stop the server.

## Run the App on a Real Android Phone (USB)

### 1. Enable USB Debugging

1. Open **Settings → About Phone**.
2. Tap **Build Number** seven times to enable Developer Options.
3. Open **Developer Options** and enable **USB Debugging**.
4. Connect your phone to the computer using a USB cable.
5. Allow the USB debugging permission when prompted.

### 2. Connect the Phone to the Local Server

Start the Node.js server using `npm start`.

Open PowerShell and run:

```powershell
cd C:\Users\<you>\AppData\Local\Android\Sdk\platform-tools

.\adb devices
.\adb reverse tcp:8080 tcp:8080
```

Confirm that your phone appears as `device` in the connected devices list.

### 3. Run the Flutter App

From the Flutter project directory, execute:

```powershell
flutter run -d <phone-id> --dart-define=API_URL=http://localhost:8080
```

**Important:**
- Run `adb reverse tcp:8080 tcp:8080` again whenever the USB cable is disconnected and reconnected.
- If an Android emulator is also running, use `-s <phone-id>` with the relevant ADB command.
- The Android emulator does not require USB reverse forwarding. It can access the laptop's server through `http://10.0.2.2:8080`.

## Troubleshooting

| Problem | Solution |
|---|---|
| `npm start` says "Could not connect to PostgreSQL" | Check whether PostgreSQL is running and verify `PGPASSWORD` and `PGDATABASE` in `.env`. |
| `password authentication failed` | Correct `PGPASSWORD` in `.env` and restart the server. |
| `database "khoj" does not exist` | Create the database in pgAdmin and execute `khoj_database.sql`. |
| `EADDRINUSE :8080` | Another process is already using port 8080. Stop the existing server or change `PORT`. |
| App says "Can't reach the server" on the phone | Run `adb reverse tcp:8080 tcp:8080` again and verify the `/health` endpoint. |
| `401` on every request | Ensure `FIREBASE_PROJECT_ID` in `.env` matches the Firebase project used by the Flutter app. |

## Project Structure

| File | Description |
|---|---|
| `src/index.js` | Starts the server and handles error responses. |
| `src/auth.js` | Verifies Firebase tokens, loads user profiles, and links test accounts. |
| `src/shape.js` | Converts database rows into the JSON structures expected by the app. |
| `src/routes/account.js` | Handles profiles, photos, addresses, saved items, notifications, and support. |
| `src/routes/catalog.js` | Handles categories, listings, search, suppliers, reviews, and photos. |
| `src/routes/enquiries.js` | Handles enquiries, quotations, acceptance, and conversations. |
| `src/routes/supplier.js` | Handles supplier business profiles, listings, logos, cover photos, and documents. |
| `src/routes/admin.js` | Handles the admin dashboard, verification, moderation, categories, users, reports, and settings. |

## API Routes

All API routes use the `/api` prefix and require an `Authorization: Bearer <Firebase ID token>` header, except for `GET /api/settings`.

### Account

| Method | Endpoint |
|---|---|
| GET | `/me` |
| POST | `/me/buyer` |
| POST | `/me/supplier` |
| PATCH | `/me` |
| DELETE | `/me` |
| PUT | `/me/photo` |
| GET | `/users/:uid/photo` |
| GET, POST | `/me/addresses` |
| PUT, DELETE | `/me/addresses/:id` |
| GET | `/me/saved?type=` |
| PUT, DELETE | `/me/saved/:type/:refId` |
| GET | `/me/notifications` |
| GET | `/me/notifications/unread` |
| POST | `/me/notifications/read-all` |
| POST | `/me/notifications/:id/read` |
| DELETE | `/me/notifications/:id` |
| POST | `/support` |
| GET | `/settings` |

### Browse and Catalogue

| Method | Endpoint |
|---|---|
| GET | `/categories` |
| GET | `/categories/:id` |
| GET | `/listings?category=&material=&supplier=&limit=` |
| GET | `/listings/search?q=` |
| GET | `/listings/:id` |
| GET | `/listings/:id/photos/:slot` |
| GET | `/suppliers` |
| GET | `/suppliers/:id` |
| GET | `/suppliers/:id/media/:kind` |
| GET | `/suppliers/:id/documents` |
| GET | `/suppliers/:id/reviews` |
| GET, PUT | `/suppliers/:id/reviews/mine` |
| DELETE | `/suppliers/:id/reviews/:buyerUid` (Admin) |

### Enquiries and Chat

| Method | Endpoint |
|---|---|
| POST | `/enquiries` |
| GET | `/me/enquiries` |
| GET | `/my/supplier/enquiries` |
| GET | `/enquiries/:id` |
| POST | `/enquiries/:id/open` |
| POST | `/enquiries/:id/reply` |
| POST | `/enquiries/:id/close` |
| POST | `/enquiries/:id/accept` |
| GET, POST | `/enquiries/:id/messages` |

### Supplier Portal

| Method | Endpoint |
|---|---|
| GET, PATCH | `/my/supplier` |
| PUT | `/my/supplier/media/:kind` |
| PUT | `/my/supplier/documents` |
| GET, POST | `/my/listings` |
| PUT, PATCH, DELETE | `/my/listings/:id` |

### Admin

| Method | Endpoint |
|---|---|
| GET | `/admin/counts` |
| GET | `/admin/suppliers` |
| POST | `/admin/suppliers/:id/verification` |
| GET | `/admin/suppliers/:id/log` |
| POST | `/admin/suppliers/:id/notes` |
| GET | `/admin/listings?supplier=` |
| POST | `/admin/listings/:id/hide` |
| POST | `/admin/listings/:id/restore` |
| GET, POST | `/admin/categories` |
| PUT, DELETE | `/admin/categories/:id` |
| GET | `/admin/users` |
| GET | `/admin/users/:uid/enquiry-count` |
| GET | `/admin/enquiries?limit=&since=` |
| DELETE | `/admin/enquiries/:id` |
| GET | `/admin/support` |
| PATCH | `/admin/support/:id` |
| PATCH | `/admin/settings` |

## Photo Handling

Photos are uploaded as Base64-encoded data inside JSON request bodies:

```json
{"bytes": "..."}
```

The server returns photos as standard image files.