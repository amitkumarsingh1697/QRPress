# QRPress SaaS — architecture & product plan

## Positioning

**Beachhead market:** independent retail — small chains, single stores,
D2C labels and garment brands that print QR labels in-house (product,
shelf-edge, hang tags, returns) on system printers and cheap thermal
label printers.

Their pain today: generic QR generators (single codes, watermarks, no
batch), spreadsheet→label-software glue, and no record of what was
printed. QRPress sells the whole loop: **design once (brand), generate in
batch, print anywhere, see usage.**

## Tenancy model

```
User (auth identity)
 └─ Membership (role: owner/admin/designer/printer/viewer)
     └─ Organization = Workspace  ← billing unit (plan lives here)
         ├─ Brand profile (colours, name, website)
         ├─ QR assets (the codes) · Templates (global + custom)
         ├─ Print jobs · Usage events (metering!)
         ├─ API keys · Webhooks · Subscription (Stripe)
```

One user can belong to many orgs (branch managers); switching workspace in
the app switches the tenant context everywhere. Plan limits:

| | Free | Pro — $12/ws/mo | Team — $29/ws/mo |
| --- | --- | --- | --- |
| Seats | 1 | 3 | 15 |
| QR creations / month | 50 | 1,000 | unlimited |
| Batch rows / job | 25 | 500 | 5,000 |
| Workspaces | 2 | 5 | 20 |
| Logo embedding · premium templates · brand profiles | – | ✓ | ✓ |
| Analytics CSV export | – | ✓ | ✓ |
| API access · webhooks | – | – | ✓ |

India pricing: Pro ₹799/mo, Team ₹1,999/mo (yearly = 2 months free).
Position against "free generator + manual label software": the paid value
is batch + brand consistency + print history + team seats.

## Local-first now, cloud-ready

The shipped build is **local-first**: `SaaSStore` persists workspaces,
plans, team, events and keys on-device (SharedPreferences) and the UI
already behaves like the SaaS product (workspace switcher, paywalls,
usage meters, API keys, webhook test events). This makes the product
demonstrable and usable offline — and keeps printing working in stores
with bad Wi-Fi, which is a feature, not a compromise.

Cloud exists as deploy-ready code (`backend/supabase/schema.sql`, RLS on
every table). Sync design for v1:

- **Assets/events are append-mostly** → outbox queue on device, upsert by
  UUID to `qr_assets` / `usage_events` when online; idempotent retries.
- **Settings** (brand, workspace name, members) → last-write-wins with
  `updated_at` until v2 CRDT-free forms are needed (they aren't).
- **Plans are never client-authoritative** — `subscriptions` is written
  only by the Stripe webhook (service role); the client reads its plan
  and mirrors it for offline gating.

## Billing (Stripe)

- Products: `QRPress Pro (workspace)`, `QRPress Team (workspace)`,
  monthly + yearly prices; 14-day Team trial, no card.
- App deep-links to Stripe-hosted Checkout (`showCheckoutDialog` is the
  seam). Success → webhook `checkout.session.completed` /
  `customer.subscription.*` → upsert `subscriptions` + `organizations.plan`.
- Metering guardrail: API/batch creation checks
  `creations_this_month(org)` against the plan in the API layer, not the
  client. Downgrade grace: assets stay readable/prints allowed, creation
  throttles to the new limit.
- India alternative: Razorpay subscriptions behind the same
  `BillingService` interface.

## API (Team plan)

```
POST /v1/qr            {type, payload|fields, caption, colours…, template_id?}
                       → {id, image_url (PNG/SVG), payload}
POST /v1/batch         {items:[{caption,payload}…], template_id, layout}
                       → {job_id, pdf_url}        (A4 label sheet or thermal ESC/POS stream)
GET  /v1/assets/:id    → asset + signed image URL
GET  /v1/usage         → creations/prints this month vs plan limits
```

Auth: `Authorization: Bearer qp_live_…` (SHA-256 hashed at rest, prefix
shown in UI). Rate limits per plan (Free: n/a · Team: 300 req/min).
Webhooks (`qr.created`, `qr.printed`, `batch.completed`,
`subscription.*`) POST JSON with HMAC-SHA256 signature header
`QRPress-Signature` — POS/ERP favourite use-case: "sale → print price
label" automation.

## Why this can charge money

1. **Batch is the killer feature** — 500-label runs from a spreadsheet
   paste, printed as sheets or sequential thermal labels. Free generators
   don't do this well.
2. **Brand consistency** — saved brand colours/templates mean every store
   prints the same label, every time.
3. **Print-anywhere** — system dialogs (any office printer) *and* ₹2,000
   thermal label printers from one app.
4. **Audit trail** — who created/printed what, when (usage events),
   exportable for ops/finance.
5. **API** — POS/ERP integration locks QRPress into the till workflow.

## Roadmap

- **v1.1** Supabase auth + sync (above), Stripe checkout, team invites by
  email (real), roles enforced server-side.
- **v1.2** CSV file upload for batch (pick a `.csv` of SKU/price), product
  templates for apparel/food, scheduled label jobs.
- **v1.3** QR scanner (scan shelf label → open product page/asset),
  Shopify/WooCommerce product sync ("import catalogue → label run").
- **v2** Multi-location approvals (designer drafts → owner approves →
  store prints), print-shop marketplace presets, SSML/API v2.
