# QRPress pricing & market notes

**Who pays:** retail SMBs printing QR labels in-house — clothing stores,
footwear, kirana/modern trade, D2C brands packing orders, repair/asset
registers. Buyer = store owner/manager; user = floor staff with a phone
and a thermal label printer.

## Tiers (per workspace, monthly)

| | Free | Pro | Team |
| --- | --- | --- | --- |
| Price (USD) | $0 | **$12** | **$29** |
| Price (India) | ₹0 | **₹799** | **₹1,999** |
| Yearly | — | 2 months free | 2 months free |
| Seats | 1 | 3 | 15 |
| QR creations / month | 50 | 1,000 | Unlimited |
| Batch labels / job | 25 | 500 | 5,000 |
| Workspaces | 2 | 5 | 20 |
| Logo in QR · brand profile | – | ✓ | ✓ |
| Premium templates (hang tags, asset tags…) | basic 3 | ✓ | ✓ |
| Analytics CSV export | – | ✓ | ✓ |
| API + webhooks (POS/ERP automation) | – | – | ✓ |
| Print: system · sheet · thermal | ✓ | ✓ | ✓ |

Rationale: a single clothing store prints 100–500 labels/month, so Pro's
1,000-cap rarely binds; Team is bought by chains (seat + API value), not
by raw volume. Per-workspace (not per-seat) billing matches how stores
think ("per store per month") and makes the till-counter sale simple.

## Unit economics sketch (per workspace)

- Infra at 1k workspaces: Supabase free→$25 tier + bandwidth ≈ $0.05–0.15
  per workspace/month; Stripe fee ≈ 3% (IN: Razorpay 2%).
- Gross margin per Pro workspace ≈ $16–17/mo blended (Pro/Team mix).
- Printers/consumables are *not* sold by QRPress — partner with thermal
  printer sellers for activation bundles (printer + 3 months Pro).

## Go-to-market (first 90 days)

1. **App stores** — ASO: "QR label printer", "batch QR generator",
   "thermal label printer app". Free tier is the funnel.
2. **Thermal-printer sellers & POS dealers** (IndiaMART/Amazon
   listings often bundle a free label app) — QRPress as the better
   bundled app, dealer activation codes for Pro trials.
3. **Shopify/WooCommerce** — list a free import app ("catalogue → label
   run"), upgrade inside.
4. **Content** — "print 500 hang tags from Excel in 2 minutes" demos
   (video), garment-market clusters (Tiruppur, Surat, Ludhiana, Delhi
   Sadar) are dense first targets.

## Metrics to watch

Activation (first print), batch runs/week, Pro trials → paid conversion
(target ≥ 8%), Team attach (API keys created), churn by reason (garment
seasonality is real — yearly plans smooth it).
