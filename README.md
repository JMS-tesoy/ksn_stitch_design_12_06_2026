# ksn_stitch_design_12_06_2026

Flutter client for the KSN shared Supabase backend.

## Local backend config

The app reads `SUPABASE_URL` and `SUPABASE_ANON_KEY` at build time from
`supabase.local.json` in this folder (next to `pubspec.yaml`):

```json
{
  "SUPABASE_URL": "https://<project>.supabase.co",
  "SUPABASE_ANON_KEY": "<anon-key>"
}
```

This file is gitignored — never commit it. The values are compiled into the
app only when Flutter is launched with
`--dart-define-from-file=supabase.local.json`. Hot reload/restart cannot add
them; rebuild or reinstall if the config changes.

## Run on a USB Android device

Use whichever launch method you prefer:

1. **Qoder IDE / VS Code:** select **Flutter (USB debug, shared backend)** from
   the Run and Debug panel. It is defined in `.vscode/launch.json`.
2. **Android Studio:** press Run on `main.dart`; the local configuration in
   `.idea/runConfigurations/main_dart.xml` passes the define flag. On a fresh
   clone you can also add `--dart-define-from-file=supabase.local.json` under
   **Edit Configurations → Additional run args**.
3. **Terminal (any launcher):**

   ```bash
   dart run tool/run_debug.dart
   ```

   The script validates `supabase.local.json`, selects the only connected USB
   Android device, and runs Flutter with the define flag. With more than one
   Android device, pass `-d <device-id>`; any other arguments are forwarded to
   `flutter run`.

Raw command equivalent:

```bash
flutter run -d <device-id> --dart-define-from-file=supabase.local.json
```

Release/APK build:

```bash
dart run tool/build_release.dart
```

The script validates `supabase.local.json` and always passes
`--dart-define-from-file=supabase.local.json`. Release Android builds also
fail at Gradle configuration time if `SUPABASE_URL` or `SUPABASE_ANON_KEY`
is missing, so a plain `flutter build apk --release` cannot silently produce
an unconfigured APK. Additional arguments are forwarded to `flutter build`:

```bash
dart run tool/build_release.dart --split-per-abi
```

Raw command equivalent:

```bash
flutter build apk --release --dart-define-from-file=supabase.local.json
```

## Checks

```bash
flutter analyze
flutter test
```

Tests use fake repositories and do not require `supabase.local.json`.
