# Security (Phase 1–2 state)
- RLS enabled on every table in migrations 0002–0004; no table is readable by `anon`.
- Profile `is_verified`/`deleted_at` are protected by trigger; users cannot self-verify.
- Follow status for private accounts is forced server-side (trigger).
- `admin_roles` has no write policy → role changes only via service role; users cannot self-escalate.
- `admin_audit_logs` is append-only (UPDATE/DELETE/TRUNCATE blocked by triggers); writes only via service role.
- Post visibility, blocks and private accounts are enforced in `can_view_post()`.
- App ships only the anon key, passed with `--dart-define`; `.gitignore` excludes keystores, plist/json secrets.

Not yet done (PENDING): rate limiting, storage bucket policies, upload validation,
2FA, E2EE design, MASVS/ASVS test plan, penetration testing.
