# Keep & Clear

Smart Expiry and Local Disposal Guide — an app for households in Sibu, Sarawak, to waste less food
and dispose of what is left correctly.

Households sign in through Supabase Auth in the Flutter client; the web console lets council
administrators maintain the recycling centres and item categories the app shows. Both clients talk
to the **same Supabase project** — the admin console calls it directly from the browser, and
row-level security (see `supabase/schema.sql`) decides who may read or write what. There is no
other backend.

- Live web admin console: <https://sibu-smart-expiry-tracker.vercel.app/>

**Built and working:**
- **Secure Auth:** Supabase Auth (email/password) for households and admins, backed by Postgres
  row-level security (`auth.uid() = user_id`) and an admin-only RPC gate (`public.is_admin()`).
- **Reactive Pantry Dashboard:** repository pattern (`PantryRepository`) with a `FutureBuilder`
  view model layer over Supabase — grouped into *Use today / This week / Fresh* with pull-to-refresh.
  CRUD validated in-app; photos picked from camera or gallery, OCR label scanning on-device via ML Kit,
  uploaded to Supabase Storage (`pantry-images` bucket).
- **Local Offline Cache + Sync:** `sqflite` SQLite mirror (`pantry_cache`) plus a FIFO `pending_ops`
  write queue. Offline reads serve the last synced snapshot; offline inserts/updates/deletes queue
  locally and replay to Supabase (via PostgREST over HTTPS) on reconnect / pull-to-refresh.
- **Asynchronous Notifications:** `flutter_local_notifications` + `timezone` schedules 3-day and
  1-day expiry reminders at 09:00 local time, with per-toggle settings and a preview action.
- **Location-Aware Disposal Map:** `flutter_map` (OpenStreetMap tiles, no paid API key) + `geolocator`
  plots verified recycling centres, hardware shops, and nurseries from Supabase and computes the
  nearest facility from the user's GPS position. Falls back to a Sibu view when the user is far away.
- **Web Admin Console:** React + Vite SPA hosted on Vercel — overview, recycling centre CRUD,
  composting shop CRUD, and item category CRUD, writing straight to Supabase so the app sees updates
  on refresh.

## Building a release APK

```bash
cd flutter_mobile_app
flutter pub get
flutter test
flutter build apk --release --split-per-abi
# installable arm64 binary: build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

Note: keep R8 minification disabled (as committed in `android/app/build.gradle.kts`) — minifying
ML Kit's bundled classes causes a native startup crash on release builds.

## Quick start

```bash
cp admin/.env.example admin/.env     # set VITE_SUPABASE_URL / VITE_SUPABASE_ANON_KEY
npm install
npm run dev
```

- Admin console: <http://localhost:5173>

Admin access is a Supabase account with `profiles.is_admin = true`. There is no seeded admin
account any more — create the user in Supabase Studio (Authentication > Add user), then promote
it in the SQL editor:

```sql
update public.profiles set is_admin = true where id = '<user-uuid>';
```

**One-time setup:** run `supabase/schema.sql` in the Supabase SQL editor. It creates the tables,
the signup trigger, the RLS policies and the seeded Sibu directory (4 centres, 13 categories), and
it is safe to re-run.

## Scripts

| Command | What it does |
| --- | --- |
| `npm run dev` | Admin console on :5173 (Vite dev server) |
| `npm run typecheck` | TypeScript check for `admin`, no build output |
| `npm run build` | Type-check and build the console |
| `npm run setup:features` | Create the Flutter feature folders and print the branch rules |
| `npm run setup:features -- --check` | Report only; exits 1 if a feature file is missing |

## Team workflow (4 developers)

Two projects, four feature owners. Each developer works inside **one** feature folder and nothing
else, so two people never edit the same file.

| Owner | Feature folder | Branch prefix | Screen file |
| --- | --- | --- | --- |
| Member 1 | `flutter_mobile_app/lib/features/dashboard/` | `feature/dashboard-*` | `screens/dashboard_screen.dart` |
| Member 2 | `flutter_mobile_app/lib/features/map_disposal/` | `feature/map-disposal-*` | `screens/map_disposal_screen.dart` |
| Member 3 | `flutter_mobile_app/lib/features/sync_alerts/` | `feature/sync-alerts-*` | `screens/sync_alerts_screen.dart` |
| Member 4 | `flutter_mobile_app/lib/features/auth/` | `feature/auth-*` | `screens/login_screen.dart` |
| Tech lead | `lib/main.dart`, `lib/core/`, `lib/features/shell/`, `pubspec.yaml` | `chore/*`, `fix/*` | `shell/main_navigation_screen.dart` |

**Shared files are tech-lead only.** `main.dart`, `lib/core/` (theme, config, shared widgets),
`lib/features/shell/` (the bottom-nav shell) and `pubspec.yaml` are owned by the lead. If a feature
needs a new dependency or a new tab, ask — do not edit them in a feature branch, because that is the
one place two branches will conflict.

### Rules

1. **Never commit to `main`.** Branch from an up-to-date `main`:
   ```bash
   git switch main && git pull
   git switch -c feature/dashboard-expiry-countdown
   ```
2. **One branch, one feature, one screen.** Stay inside your feature folder. If you need something
   from `core/`, read it; don't change it.
3. **Commit style:** `feat(<feature>): <what changed>`, `fix(<feature>): ...`,
   `test(<feature>): ...`. Feature names are `auth`, `dashboard`, `map-disposal`, `sync-alerts`.
4. **Pull `main` before opening a PR** and fix conflicts in your branch, not in `main`:
   ```bash
   git fetch origin && git rebase origin/main
   ```
5. **Every PR needs one reviewer** (the tech lead for shared-file changes, a teammate otherwise)
   and must build: `cd flutter_mobile_app && flutter analyze && flutter test`.
6. **Squash-merge into `main`.** One feature, one commit on `main`. Never force-push `main`.
7. **Delete the branch after merge.** `git switch main && git pull && git branch -d <branch>`.

### Step by step: pushing your work (feature developers)

Do this once, the first time you work on the project.

```bash
git clone https://github.com/NathanClyde1/sibu-smart-expiry-tracker.git
cd sibu-smart-expiry-tracker
npm install
npm run setup:features
```

Then every time you start a task:

```bash
# 1. get the latest main
git switch main
git pull

# 2. make your own branch - <task> is a few words, hyphens not spaces
git switch -c feature/map-disposal-google-maps
```

Build your feature. Then save it:

```bash
# 3. see what you changed
git status

# 4. stage and commit
git add -A
git commit -m "feat(map-disposal): plot verified Sibu drop-off points"

# 5. push. The first push needs -u so git remembers the remote branch.
git push -u origin feature/map-disposal-google-maps
```

`git push` uploads your branch. It does **not** put your code into `main` — that is deliberate. Now:

1. Open the repo on GitHub. A yellow bar offers **Compare & pull request**.
2. Base = `main`, compare = your branch. Fill in what you changed and what you tested.
3. Request a review from the tech lead (or a teammate if you only touched your own folder).
4. Wait for the review. Push more commits to the same branch to address comments — the PR updates
   automatically.
5. The lead **squash-merges** it. Do not merge your own PR.

After it is merged:

```bash
git switch main
git pull
git branch -d feature/map-disposal-google-maps
```

### When things go wrong

| Message / situation | Fix |
| --- | --- |
| `Updates were rejected because the remote contains work…` | `main` moved. Run `git pull --rebase origin main`, fix any conflicts, then `git push` again. |
| `fatal: The current branch main has no upstream branch` | You are on `main`. `git switch -c feature/<feature>-<task>` first, then push. |
| You committed to `main` by mistake (not pushed yet) | `git switch -c feature/<feature>-<task>` — the commit moves to the new branch, `main` is clean. |
| You committed to `main` **and** pushed | Tell the lead before doing anything else. Do not force-push. |
| `error: Your local changes would be overwritten` | `git stash`, do the pull/rebase, then `git stash pop`. |
| Merge conflict | Open the file, keep both sides where it makes sense, delete the `<<<<<<<` markers, then `git add <file>` and `git rebase --continue`. |
| `flutter: command not found` | Install Flutter and add it to PATH; you cannot run the app without it. |
| Push asks for a password | GitHub no longer accepts passwords. Use a personal access token as the password, or install the GitHub CLI (`gh auth login`). |

**Never run** `git push --force`, `git push origin main`, or `git reset --hard` on a branch with work
you have not pushed. Everything else is recoverable; those three can lose your work or someone
else's.

### Scaffolding

`npm run setup:features` creates any missing feature folders and lists the ownership table. It
**never writes Dart source**, so it cannot overwrite work in progress. If a starter file is
missing, restore it from `main`:

```bash
git checkout main -- flutter_mobile_app/lib
```

## Mobile client

`flutter_mobile_app/` is a Flutter app: sign in, create a household, view the account, sign out.
Authentication runs on **Supabase Auth**; the session is persisted by `supabase_flutter` in platform
secure storage. The signed-in shell is a four-tab bottom nav (Pantry, Dispose, Alerts, Account)
wired in `lib/features/shell/main_navigation_screen.dart`.

```bash
cd flutter_mobile_app
flutter create --platforms=android,ios .   # generates android/ and ios/ - commit them
flutter pub get
flutter run
```

**One-time setup:** run `supabase/schema.sql` in the Supabase SQL editor. It creates `profiles`,
the trigger that fills it on signup, the row-level security that keeps `is_admin` out of reach of
the client, and the tables the app reads (`recycling_centers`, `item_categories`,
`pantry_items`).

Point at a different project with
`--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`.

### Native plugins (camera + OCR)

`image_picker` and `google_mlkit_text_recognition` are in `pubspec.yaml` for the "scan an item"
flow. They are native, so the platform folders must match on every machine:

- **Flutter 3.32 / Dart 3.8 or newer** is the floor (set by the ML Kit plugin).
- Run `flutter create --platforms=android,ios .` **once** and commit `android/` and `ios/`. They are
  no longer gitignored, and `pubspec.lock` is committed too, so all four developers resolve the same
  plugin versions. Without this, each machine gets a different `minSdk` and iOS target.
- **Android:** ML Kit needs `minSdkVersion 21` (the generated default satisfies it). No storage
  permission is needed — Android 13+ uses the system photo picker, and camera capture goes through
  an intent.
- **Android NDK 28.2.13676358 is required**, even though no plugin compiles C/C++. Flutter 3.47
  forces an NDK download so AGP can strip debug symbols from ML Kit's prebuilt libraries. Install it
  once — easiest is Android Studio → SDK Manager → SDK Tools → **NDK (Side by side)**, or from a
  terminal:

  ```powershell
  & "$env:LOCALAPPDATA\Android\Sdk\cmdline-tools\latest\bin\android.exe" sdk install "ndk/28.2.13676358"
  ```

  Note the `ndk/` slash form. `ndk@28.2.13676358` and `ndk;28.2.13676358` both fail on the new Android
  CLI. Without the NDK, Gradle fails with "Android sdkmanager did not install NDK".
- **iOS:** raise the deployment target to 15.0 in `ios/Podfile` (`platform :ios, '15.0'`), and add
  `NSCameraUsageDescription` and `NSPhotoLibraryUsageDescription` to `ios/Runner/Info.plist`. iOS
  rejects the app at runtime without those strings.
- OCR runs on-device; there is no API key and no network call. The bundled text model adds roughly
  4 MB per Android ABI.

Only the tech lead edits `pubspec.yaml` — ask before adding another plugin.


## Security notes

- Both households and admins are Supabase identities now — one user store, one database.
- Admin writes (centres, categories) are gated by the `public.is_admin()` policy; the directory is
  publicly readable so the mobile app needs no login to show the map.
- `profiles.is_admin` is not client-writable — **column grants only**. Row-level security cannot
  stop it: the row belongs to the user, so the policy allows the update. Re-granting `is_admin` for
  convenience reopens the hole for every signed-in user.
- Registration can only ever create a household: the client inserts into `profiles`, where the
  grants do not cover `is_admin`.
- The admin console's session lives in localStorage (supabase-js default) so a reload stays signed
  in. That is softer than the retired Express stack's httpOnly cookie, and acceptable here because
  the console holds no secrets beyond this directory — keep third-party scripts out of
  `admin/index.html`.
- Supabase Auth rate-limits and hashes passwords server-side.
- Seeded coordinates are approximate and must be verified before the app routes anyone with them.
