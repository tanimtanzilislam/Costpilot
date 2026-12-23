# CostPilot Flutter

CostPilot is an Android-only Flutter app for tracking monthly income, expenses,
category budgets, and spending summaries. It keeps a local copy with
`shared_preferences` and can sync signed-in accounts with Supabase.

## Languages

The app is available in English and Bangla. On first launch it follows the
device language when Bangla is selected; otherwise it starts in English. Users
can change the language on the sign-in screen or under **Settings → Language**.
The selection is saved on the device.

## Requirements

- Flutter SDK with Dart 3.6 or newer
- Android Studio or Android command-line tools

## Run

Connect an Android device or start an Android emulator. From this directory,
fetch the packages and launch the app:

```powershell
flutter pub get
flutter run -d <android-device-id>
```

Build a release APK with:

```powershell
flutter build apk --release --target-platform android-arm,android-arm64
```

## Supabase setup

The app is configured with this project's Supabase URL and publishable client
key in `lib/config/supabase_config.dart`. These client values are public; never
put a Supabase `service_role` or secret key in the Flutter app.

1. In Supabase, open **SQL Editor**, paste and run [`supabase/schema.sql`](./supabase/schema.sql).
   The script creates the transaction, budget, and monthly savings tables with
   per-user Row Level Security policies. If the project database already
   exists, run the script again to add the monthly savings table.
2. In **Authentication → Providers**, enable Email. If email confirmation is
   enabled, users must tap the confirmation link in their registration email
   before signing in. Add
   `io.costpilot.costpilot://login-callback` under **Authentication → URL
   Configuration → Redirect URLs** so confirmation links return to the app.
   Each person must create or sign in to their own account before viewing or
   entering financial data.
   Supabase limits repeated confirmation-email requests. CostPilot shows the
   retry countdown and temporarily disables signup/resend requests; users can
   still sign in during an email cooldown. For higher email volume, configure
   a custom SMTP provider and review **Authentication → Rate Limits**.
   Password recovery is available from **Forgot password?** on the sign-in
   screen. It sends a recovery email code; the user enters that code and a new
   password in CostPilot. In **Authentication → Email Templates → Reset
   Password**, include `{{ .Token }}` in the message so the one-time code is
   visible to the user. Supabase still applies its email rate limits.
3. Supabase Authentication stores account credentials in its protected
   `auth.users` system; passwords are not stored in the app's finance tables.
   The finance tables use each authenticated user's ID and Row Level Security
   so one account cannot read another account's records.
4. Income and expenses are entered manually with **Add transaction**. New
   accounts start with no sample transactions. Set a monthly savings amount on
   the dashboard; it must be below that month’s income and is deducted from the
   available balance.
5. In SQL Editor, run [`supabase/app_updates.sql`](./supabase/app_updates.sql).
   It creates a single-row app version table. Anonymous users can read release
   metadata; only an administrator using the Supabase dashboard can change it.
6. In **Storage → Buckets**, keep the `costpilot-apk` bucket public so phones
   can download the release APK. Public access is read-only from the app; do not
   add an anonymous upload policy or put a service-role key in the app.

## In-app Android updates

The app checks the public `app_versions` row at startup and from **Settings →
Check for Updates**. An optional release can be dismissed; that version will
not prompt again automatically on each launch. A forced release cannot be
dismissed. Android always asks the user to confirm installation.

To publish a release:

1. Increase both values in `pubspec.yaml`, for example `version: 1.0.8+9`.
   The number after `+` is the Android version code and must increase on every
   release.
2. Build the APK with
   `flutter build apk --release --target-platform android-arm,android-arm64`.
   This produces one APK for 32-bit and 64-bit ARM Android phones.
3. Upload the new APK to **Storage → costpilot-apk** as `app-release.apk`,
   replacing the existing object rather than creating a second filename. This
   preserves the same download URL for every release:
   `https://awoxirbvdqburzosgryt.supabase.co/storage/v1/object/public/costpilot-apk/app-release.apk`.
4. In SQL Editor, insert or update the single release row, using the exact
   `version` and build number from `pubspec.yaml`:

   ```sql
   insert into public.app_versions
     (id, latest_version, version_code, apk_url, force_update, release_notes, updated_at)
   values
     (1, '1.0.8', 9,
      'https://awoxirbvdqburzosgryt.supabase.co/storage/v1/object/public/costpilot-apk/app-release.apk',
      false, 'bKash launch from the dashboard. / ড্যাশবোর্ড থেকে bKash খোলার সুবিধা।', now())
   on conflict (id) do update set
     latest_version = excluded.latest_version,
     version_code = excluded.version_code,
     apk_url = excluded.apk_url,
     force_update = excluded.force_update,
     release_notes = excluded.release_notes,
     updated_at = now();
   ```

The existing Android application ID is `com.costpilot.cost_pilot`. The current
Gradle configuration signs release builds with the local Android **debug
keystore**. To update already-installed copies, build future APKs on the same
machine and preserve `%USERPROFILE%\.android\debug.keystore`; changing the
application ID or signing key prevents Android from applying an in-place
update. Do not uninstall the existing app to update it.

Versions before 1.0.1 do not contain the updater. Those installs need to open
the same `app-release.apk` URL once; later versions can update from inside the
app.

To override the bundled project settings for another environment, pass
`SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` as Dart compile-time defines.
For example:

```powershell
flutter run `
  --dart-define=SUPABASE_URL=https://your-project.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=your-publishable-key
```

Edits are saved locally first and synced when online. Failed cloud writes stay
queued on the device; use **Sync now** or reopen the app to retry. Local caches
are separated by account on the same device. When an existing session opens
without internet, the app offers the saved account data offline.

## Current scope

- Dashboard with monthly totals, editable savings allocations, and a seven-day
  cash-flow chart
- Dashboard shortcut to launch bKash on Android or open the bKash website on web
- Add, edit, and delete income and expense transactions
- Browse saved transaction history by month and compare monthly income/expenses
- Category budgets with editable limits
- Monthly spending breakdown, dark-mode toggle, and English/Bangla UI
- On-device persistence and per-user Supabase sync for transactions, budgets,
  and monthly savings
- Supabase email/password authentication and Row Level Security

SQLite migration, recurring transactions, and PDF/Excel exports are not wired
up yet. The Flutter SDK is required to fetch packages, analyze, and build this
project.
