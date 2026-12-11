# Setup
1. Install Flutter (stable) and the Supabase CLI. Create a Supabase project.
2. `./scripts/bootstrap_mobile.sh` → generates android/ios, runs analyze + tests. Commit them.
3. `supabase link --project-ref <ref> && supabase db push` (from `backend/`).
4. Run: `flutter run --dart-define=SUPABASE_URL=<url> --dart-define=SUPABASE_ANON_KEY=<anon key>`
5. GitHub → Settings → Secrets: `SUPABASE_URL`, `SUPABASE_ANON_KEY`.
6. Actions: `tests` (every push), `android-build` / `ios-build` (manual or `v*` tag).
Blocked on you: Android keystore, Apple Developer certificates/profiles, Firebase project.
