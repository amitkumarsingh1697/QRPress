# Deploy QRPress anywhere — Vercel (web) + Supabase (backend)

Goal: open QRPress from any browser/phone, anywhere, at your own URL —
with a real multi-tenant backend (auth, workspaces, sync, plans) behind it.

```
┌──────────────────────────────┐      ┌───────────────────────────────┐
│  Vercel — static web build    │      │  Supabase                     │
│  (build/web from this repo)   │─────▶│  Postgres + RLS (tenants)     │
│  qrpress.vercel.app           │      │  Auth (email OTP / Google)    │
│  your-domain.com (optional)   │      │  Storage (org-assets bucket)  │
└──────────────────────────────┘      └───────────────────────────────┘
        ▲                                        ▲
        │  git push to main → auto-deploy        │  Stripe webhook (billing,
        └────────────────────────────────────────┘  service role only) — phase 2
```

The repo already contains `vercel.json` + `tool/vercel-build.sh`
(installs Flutter in the Vercel builder and runs
`flutter build web --release`, forwarding `SUPABASE_URL` /
`SUPABASE_ANON_KEY` via `--dart-define`).

---

## Part A — Deploy the web app on Vercel (≈10 min)

1. Push this repo to GitHub `main` (done:
   [github.com/amitkumarsingh1697/QRPress](https://github.com/amitkumarsingh1697/QRPress)).
2. Go to [vercel.com/new](https://vercel.com/new) → sign in with GitHub →
   **Import** the `QRPress` repository.
3. Project settings (mostly auto-detected from `vercel.json`):
   - **Framework Preset:** Other
   - **Root Directory:** `./`
   - **Build Command / Install Command:** leave as configured in
     `vercel.json` (do not override — Flutter must be installed first)
4. (Optional, first deploy) skip env vars — the app runs fully
   local-first without them. Add them in Part C and redeploy.
5. Click **Deploy**. First build downloads the Flutter SDK (~1–2 GB
   tarball) so it takes **5–10 minutes**; later builds reuse the cache.
6. Open your `*.vercel.app` URL (hard refresh `Ctrl+Shift+R` once — the
   deploy config already sends `no-cache` headers for `main.dart.js`).

**Custom domain:** Vercel project → Settings → Domains → add yours
(e.g. `app.qrpress.com`) and follow the DNS record it shows
(your registrar → CNAME/A). SSL is automatic.

**Updates & rollback:** every push to `main` auto-deploys; feature
branches get preview URLs; *Deployments* tab → ⋯ → Promote/Rollback to
revert instantly.

> Plans: Vercel Hobby is free for personal use; commercial production
> use requires the Pro plan ($20/mo) per Vercel's terms.

## Part B — Create the Supabase backend (≈15 min)

1. Create a project at [supabase.com](https://supabase.com):
   name `qrpress`, region **Asia Pacific (Mumbai)** for India users
   (or Singapore), set a strong DB password and **save it**.
2. **Apply the schema:** SQL Editor → New query → paste
   [`backend/supabase/schema.sql`](../backend/supabase/schema.sql) → Run.
   This creates organisations, memberships/roles, brand profiles, QR
   assets, templates, print jobs, usage events, hashed API keys,
   webhooks and subscriptions — all with Row Level Security so tenants
   can only ever see their own workspace data.
   *(CLI alternative: `supabase link --project-ref <ref>` then
   `supabase db push` — see [`backend/README.md`](../backend/README.md).)*
3. **Enable Auth:** Authentication → Providers → enable **Email**
   (OTP/magic link; turn on “Confirm email” off for testing, on for
   production) and optionally **Google** (needs a Google OAuth client —
   paste its ID/secret in the provider settings).
4. **Redirect URLs:** Authentication → URL Configuration → add:
   - `https://<your-app>.vercel.app/**`
   - `http://localhost:7357/**` (local dev)
   - your custom domain `https://app.yourdomain.com/**`
5. **Storage:** Storage → New bucket `org-assets`, **Private**. Add a
   policy scoping objects to the owner org folder
   (`<org_id>/logos/...` + the `is_org_member()` check — snippet at the
   bottom of `schema.sql`).
6. **Copy your keys:** Settings → API → **Project URL** and **anon
   public** key. The anon key is safe in browsers (RLS protects data);
   **never** put the `service_role` key in the app/Vercel env for the
   client build — it belongs only in server/webhook environments.

## Part C — Connect the app to Supabase

**Ready today (no code changes):** the Vercel build script forwards
`SUPABASE_URL` / `SUPABASE_ANON_KEY` into the app via `--dart-define`.
In Vercel → Settings → Environment Variables add both (Production +
Preview), then **redeploy** (Deployments → ⋯ → Redeploy). The deployed
web app then carries your Supabase project config anywhere you open it.

Local dev with the same values:

```bash
flutter run -d chrome \
  --dart-define=SUPABASE_URL=https://<project>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<anon-key>
```

**Integration status (implemented in the app):**

1. ✅ `supabase_flutter` initialised from the dart-defines in
   `AuthService` (absent values → local-first mode with on-device
   accounts, so nothing breaks — try `admin` / `qrpress-admin` locally;
   override via `ADMIN_USERNAME`/`ADMIN_PASSWORD`).
2. ✅ Premium login/sign-up gate (`lib/screens/login_screen.dart`):
   email + password via Supabase Auth; the `handle_new_user` DB trigger
   creates profile + personal workspace + owner membership on sign-up.
3. ✅ Cloud push sync (`SyncService`): QR assets + usage events upsert
   with deterministic UUIDs after sign-in and on save; cloud
   organisations are adopted into the local store. (Asset *pull* /
   conflict resolution and Storage logo uploads are the remaining
   sync pieces.)
4. ✅ Admin console (Admin tab, admins only): all users, Free vs Paid,
   plan distribution, workspaces, assets/prints, signups (7d) and
   recent activity; per-user plan changes. To create YOUR admin in
   Supabase mode: Authentication → Users → Add user (your email +
   password, auto-confirm on) → Table Editor → `profiles` → set
   `is_admin = true` for that row → also add the email to the
   `ADMIN_EMAIL` env var in Vercel and redeploy. (On an existing
   project apply
   `backend/supabase/migrations/20261219_admin_auth.sql`.)
5. ⏳ Billing (next): Stripe-hosted Checkout from the existing upgrade
   dialog + a Supabase Edge Function webhook that upserts
   `subscriptions` / `organizations.plan` (service role). Future India
   option: Razorpay behind the same seam.

## Part D — Day-2 operations

| Task | Where |
| --- | --- |
| Ship an update | `git push origin main` → Vercel auto-deploys |
| Rollback | Vercel → Deployments → previous → Promote |
| View users/data | Supabase → Table Editor (`organizations`, `qr_assets`, `usage_events`) |
| Auth logs / errors | Supabase → Logs |
| Backups | Supabase → Database → Backups (PITR on Pro plan) |
| Custom domain SSL | Automatic via Vercel |

## Troubleshooting

| Symptom | Fix |
| --- | --- |
| Vercel build fails downloading Flutter | Re-deploy (network blip); check `FLUTTER_VERSION` env var matches an existing stable release |
| Old UI after deploy | Hard refresh (`Ctrl+Shift+R`); `main.dart.js` is served `no-cache` by `vercel.json` |
| Blank page | Browser console: check for JS errors; ensure build output is `build/web` |
| Env vars “not picked up” | Env changes need a **redeploy** (build-time `--dart-define`) |
| Login redirect errors | Add the exact origin to Supabase Auth redirect URLs (Part B.4) |
| “No rows” in tables despite using app | RLS: you're querying as a user with no membership row — check `memberships` for your `auth.uid()` |

## Costs

- **Vercel:** Hobby $0 (personal) / Pro $20/mo (commercial).
- **Supabase:** Free tier is enough to launch (500 MB DB, 1 GB storage);
  note free projects pause after inactivity — upgrade (~$25/mo) before
  selling so the backend never sleeps on a customer.
- **Domain:** ~$10–15/yr.
