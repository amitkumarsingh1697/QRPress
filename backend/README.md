# QRPress backend (Supabase-ready)

QRPress runs **local-first** today — workspaces, plans, team, batch labels
and analytics all work on-device with no server. This folder contains the
production multi-tenant backend it syncs to: Postgres schema with Row
Level Security, so one deployment can serve thousands of paying retail
workspaces safely.

## What's here

| File | Purpose |
| --- | --- |
| [`supabase/schema.sql`](supabase/schema.sql) | Organisations, profiles (incl. `is_admin`), memberships (roles), brand profiles, QR assets, templates, print jobs, usage events, hashed API keys, webhooks, subscriptions + RLS policies + plan-enforcement helper |
| [`supabase/migrations/20261219_admin_auth.sql`](supabase/migrations/20261219_admin_auth.sql) | For existing projects: admin flag, signup trigger (profile + workspace + membership), admin RLS policies, Data-API grants |

The signup trigger (`handle_new_user`) auto-provisions a profile and a
personal workspace for every new auth user. Make yourself admin by
setting `profiles.is_admin = true` for your row in the Table Editor
(and add your email to the app's `ADMIN_EMAIL` env var).

The Dart models in `lib/models/saas_models.dart` mirror these tables 1:1,
and the on-device JSON export (`Workspace → Export backup`) matches the
table shapes, so migration is a data copy, not a rewrite.

## Deploy (15 minutes)

```bash
# 1. Create a project at https://supabase.com (free tier is enough to start)
# 2. Install the CLI and link
brew install supabase/tap/supabase   # or: npx supabase
supabase link --project-ref <your-project-ref>

# 3. Apply the schema
supabase db push
#    …or paste schema.sql into the Supabase SQL editor.

# 4. Enable Auth providers you want (Email OTP / password, Google OAuth)
# 5. Create a private Storage bucket named `org-assets` (logo uploads),
#    with the org-folder policy noted at the bottom of schema.sql.
```

## Connect the app

Pass your project values at build/run time — no secrets in source:

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://<project>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<anon-key>
```

Next integration steps (in order):

1. **Auth** — Supabase Auth (email OTP + Google). On first sign-in, create
   the `organizations` + owner `memberships` rows; map local workspace id
   → `org_id` and upload local assets/events (outbox sync, see
   [`docs/SAAS_ARCHITECTURE.md`](../docs/SAAS_ARCHITECTURE.md)).
2. **Sync** — `qr_assets`, `usage_events`, `brand_profiles` upsert by id;
   last-write-wins for v1.
3. **Billing** — Stripe products/prices (Pro/Team, monthly+yearly); a
   webhook Edge Function upserts `subscriptions` + `organizations.plan`.
   The app's `showCheckoutDialog` is the placeholder for Stripe-hosted
   Checkout deep links.
4. **API** — an Edge Function (or small Deno/Node service) exposing
   `POST /v1/qr`, `POST /v1/batch`, `GET /v1/usage` authenticated by the
   hashed `api_keys`; dispatch `webhook_endpoints` on print/create events
   with HMAC signing.

## Security notes

- Tenant isolation is enforced by **RLS on every table** (`org_id` +
  `is_org_member()`), not by client-side filtering.
- API keys are stored as **SHA-256 hashes** with a display prefix; the raw
  key is shown once.
- `subscriptions` is writable only by the service role (Stripe webhook) —
  clients cannot upgrade themselves by editing rows.
- Plan limits are enforced server-side via `creations_this_month()` and
  the API layer; the in-app checks are UX only.
