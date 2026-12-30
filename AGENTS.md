# AGENTS.md

Context for anyone (human or AI) picking this repo up.

## What this project is

**Keep & Clear** (Smart Expiry and Local Disposal Guide) — an app for households in Sibu, Sarawak, to waste less
food and dispose of what is left correctly.

All six core parts are built and verified on device:

| Part | Status |
| --- | --- |
| Secure authentication | built — Supabase Auth for both households (mobile) and admins (console) |
| Web admin backend (recycling centres, composting shops, item categories) | built — React SPA on Vercel talking directly to Supabase |
| Flutter mobile client (login, register, account) | built and running on Android (release APK verified) |
| Pantry / expiry tracker (CRUD, camera/gallery upload, ML Kit OCR) | built — photos stored in `pantry-images` bucket |
| SQLite offline cache + notifications | built — `pantry_cache` + `pending_ops` FIFO replay; 3-day/1-day local alerts |
| GPS map of recycling centres + composting shops | built — `flutter_map` (OpenStreetMap) + `geolocator`, verified Sibu pins |

## One backend: Supabase

```
Flutter app  ─┐
              ├─> Supabase (Auth + Postgres + Storage)   <- single source of truth
React admin  ─┘
```

The admin console used to sit behind a local Express API with its own SQLite file. That stack was
retired: the console now calls Supabase from the browser like the mobile app does. One user store,
one database — edits in the admin console reach the app immediately (the directory tables are in
the `supabase_realtime` publication).

The phone's SQLite cache (when the pantry module lands) is **not** a second backend — it is an
offline mirror of `pantry_items`, synced by the app.

## Layout

```
admin/               React 18 + Vite admin console (SPA, talks to Supabase directly)
flutter_mobile_app/  Flutter 3 client, split into feature folders (4 developers)
supabase/            schema.sql - run once in the Supabase project, safe to re-run
scripts/             setup-features.mjs - folder scaffolding + ownership report
```

npm workspaces cover `admin` only. `flutter_mobile_app/` is a separate Flutter project.

Inside the Flutter app, each feature owns one folder so branches do not collide:

```
lib/main.dart                          tech lead - auth-state routing
lib/core/                              tech lead - theme.dart, config.dart, widgets/
lib/features/shell/                    tech lead - bottom-nav shell
lib/features/auth/                     Member 4 - screens, services, widgets
lib/features/dashboard/                Member 1 - screens
lib/features/map_disposal/             Member 2 - screens
lib/features/sync_alerts/              Member 3 - screens
```

Branch rules live in `README.md` ("Team workflow"). Shared files - `main.dart`, `core/`,
`features/shell/`, `pubspec.yaml` - are tech-lead changes only.

## Run it

```bash
cp admin/.env.example admin/.env      # set VITE_SUPABASE_URL / VITE_SUPABASE_ANON_KEY
npm install
npm run dev                           # admin console on :5173
npm run build                         # tsc + vite build
```

Admin access: a Supabase user whose `profiles.is_admin` is `true`. Create the user in Supabase
Studio, then `update public.profiles set is_admin = true where id = '<user-uuid>';`. Household
accounts that sign into the console are signed straight back out.

Mobile:

```bash
cd flutter_mobile_app
flutter create --platforms=android,ios .   # generates android/ and ios/ - commit them
flutter pub get
flutter run
```

`flutter_mobile_app/lib/core/config.dart` holds the Supabase URL and publishable key, overridable
with `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`.

Native plugins in play: `image_picker` (camera/gallery) and `google_mlkit_text_recognition`
(on-device OCR). Floor is Flutter 3.32 / Dart 3.8. `android/` and `ios/` are committed on purpose so
`minSdk`, the iOS deployment target (15.0) and the `Info.plist` camera/photo usage strings are
identical on every machine. ML Kit needs `minSdkVersion 21` and no Android permission; on iOS the
`Info.plist` keys are mandatory or the app crashes when the picker opens.

Android builds need **NDK 28.2.13676358** installed. Flutter 3.47 adds a stub CMake file so AGP
downloads the NDK to strip ML Kit's prebuilt native libraries — it is not optional, and without it
Gradle fails with "Android sdkmanager did not install NDK". Install via Android Studio → SDK Manager
→ SDK Tools → NDK (Side by side), or:

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\cmdline-tools\latest\bin\android.exe" sdk install "ndk/28.2.13676358"
```

The slash form matters: `ndk@...` and `ndk;...` are both rejected by the new Android CLI.

**Before anything works, run `supabase/schema.sql` in the Supabase SQL editor.** Without it there
is no `profiles` table, so signup leaves no profile and `isAdmin()` always returns false; and there
are no directory tables for the map or the admin console.

## Authentication — mobile and console (Supabase)

`flutter_mobile_app/lib/features/auth/services/auth_service.dart` and `admin/src/api.ts` are the
only auth entry points. They wrap `supabase_flutter` / `@supabase/supabase-js`.

- `signUp` sends `data: {full_name}`; the `handle_new_user` trigger copies it into `public.profiles`.
- Admin checks go through the `public.is_admin()` RPC (SECURITY DEFINER), never through a
  client-side flag.
- The console refuses non-admin accounts: after sign-in it checks `is_admin()` and signs the user
  back out if false.
- `profiles.is_admin` is **not client-writable**, but only because of the column grants at the
  bottom of `supabase/schema.sql`. This was verified the hard way: before those grants were
  applied, a signed-in household user could PATCH their own row and set `is_admin = true`.
  Row-level security does not stop that — the row *is* theirs, so the policy allows it. Never
  remove the revoke/grant block.
- Check it with `select has_column_privilege('authenticated','public.profiles','is_admin','UPDATE');`
  — it must return `false`.
- If email confirmation is enabled, `signUp` returns a null session and the register screen tells
  the user to confirm before signing in. Handle both cases.
- Promote an admin with SQL: `update public.profiles set is_admin = true where id = '<uuid>';`

The publishable (`sb_publishable_...`) key is meant to ship in clients. Never put the secret /
`service_role` key in either client.

Session trade-off to know about: the console keeps its Supabase session in localStorage so a page
reload stays signed in. Softer than an httpOnly cookie, fine for this data set, but keep
third-party scripts out of `admin/index.html`.

## Data model

All tables live in the Supabase project (`ywyxdmsroaqmaqyoovgb`); `supabase/schema.sql` in this
repo is the full, idempotent definition — re-running it repairs grants and fills missing seed rows.

| Table | Columns | RLS |
| --- | --- | --- |
| `profiles` | `id`, `full_name`, `household_size`, `is_admin`, `created_at` | read own or admin; update own `full_name`/`household_size` only |
| `recycling_centers` | `id`, `name`, `address`, `latitude`, `longitude`, `operating_hours`, `accepted_materials` (text[]), `notes`, `is_verified`, `created_at`, `updated_at` (plus legacy `center_type`, `is_active`) | public read; admin write |
| `item_categories` | `id`, `name`, `disposal_method` (recycle/compost/general/special), `description`, `sort_order`, `created_at`, `updated_at` | public read; admin write |
| `pantry_items` | `id`, `user_id`, `item_name`, `category`, `expiry_date`, `purchase_date` (nullable), `storage_location` (nullable), `quantity`, `image_url`, `status`, `created_at`, `updated_at` | owner only (`auth.uid() = user_id`) |

Things that will bite if forgotten:

- **`pantry_items.category` is free text** joined to `item_categories.name` — names are the join
  key, so the admin console must keep them unique (a case-insensitive unique index enforces this).
  Decide per-item disposal advice by looking the name up in `item_categories`.
- Category renames break the join for old pantry items. Prefer adding a new category over renaming.
- `updated_at` on the directory tables is maintained by trigger, not by clients.

## Seeded data is unverified

The four centres seeded by `schema.sql` come from the project brief and public listings.
**All coordinates are approximate town-level positions.** Before anything routes a real user, an
administrator must correct them in the console and tick "Verified".

## Conventions

- Admin console: TypeScript strict, Vite. Data access lives in `admin/src/api.ts` — components call
  those helpers and never `supabase` directly.
- API responses are camelCase in the client; database columns are snake_case; the mappers in
  `api.ts` convert.
- Admin UI: hand-written CSS in `admin/src/styles.css`, no UI library, no Tailwind. Reuse
  `.card`, `.btn`, `.badge`, `.field` rather than inventing new styles.
- Flutter: Material 3, seed colour `#1F7A52`, shared chrome in
  `lib/features/auth/widgets/auth_scaffold.dart`, feature screens in `lib/features/*/screens/`,
  services in `lib/features/*/services/`, shared widgets in `lib/core/widgets/`. Use `SurfaceCard`
  rather than inventing a new card style.

## Gotchas

- `flutter_mobile_app/` has no `android/` or `ios/` folders until `flutter create` is run. Run it
  once and commit them — native plugins need the platform config shared, not regenerated per machine.
- **Emulator boots with no internet** (`ping 8.8.8.8` → 100% loss, no default route). The API 37
  Play image's virtual Wi-Fi does not get a gateway. Launch it with Wi-Fi emulation off instead of
  using `flutter emulators --launch`:
  ```powershell
  & "$env:LOCALAPPDATA\Android\Sdk\emulator\emulator.exe" -avd <avd-name> -no-snapshot-load -dns-server 8.8.8.8 -feature -Wifi
  ```
  Install the app once with `adb install -r build\app\outputs\flutter-apk\app-debug.apk`, then use
  `flutter run` for hot reload.

## Next modules: where they plug in

- Pantry items: `pantry_items` exists with RLS — one household can never read another's groceries.
  Images go to a `pantry-images` storage bucket (create it in Supabase Studio, public read).
- Recycling centres for the app: read `recycling_centers` from Supabase (public read, no login
  needed). Admin edits propagate over Realtime.
- Offline cache: sqflite mirror of `pantry_items` only, not the directory — centres should stay
  fresh from the network.
- Notifications: `flutter_local_notifications` + a scheduled local check; no push server needed.
