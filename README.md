# 📷 QRPress

**Generate QR codes. Print them on any printer.**

![Flutter](https://img.shields.io/badge/Flutter-3.19%2B-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.3%2B-0175C2?logo=dart&logoColor=white)
![Android](https://img.shields.io/badge/Android-supported-3DDC84?logo=android&logoColor=black)
![iOS](https://img.shields.io/badge/iOS-supported-black?logo=apple&logoColor=white)
![Web preview](https://img.shields.io/badge/Web-preview%20included-0F766E)
![License](https://img.shields.io/badge/License-MIT-green)

**🌐 Live app:** [https://qrpress-omega.vercel.app](https://qrpress-omega.vercel.app) ·
**Repository:** [github.com/amitkumarsingh1697/QRPress](https://github.com/amitkumarsingh1697/QRPress)

QRPress is a Flutter app for Android & iOS that creates QR codes in seconds
— text, links, Wi-Fi, contacts, phone, SMS and email — styles them with
colours, captions and a centre logo, then prints them on **almost any
printer**: your phone's system/AirPrint printers, Bluetooth thermal label
printers, or Wi-Fi network thermal printers.

**New — QRPress SaaS (retail-first B2B edition):** multi-workspace tenants
(per-store), team roles, per-workspace Free/Pro/Team plans with real
entitlement gating, **batch label generation** (a whole product catalogue
→ label sheet or thermal run), retail templates, brand profiles, a usage
Insights dashboard, API keys + webhooks, workspace backup export — and a
deploy-ready multi-tenant Supabase backend in [`backend/`](backend/README.md).
See [`docs/SAAS_ARCHITECTURE.md`](docs/SAAS_ARCHITECTURE.md) and
[`docs/PRICING.md`](docs/PRICING.md).

<p align="center">
  <img src="docs/screenshots/01-create-qr.png" width="860" alt="QRPress create screen with a live QR preview">
</p>

---

## ✨ Features

| Area | Highlights |
| --- | --- |
| **Create** | 7 content types (Text, Web link, Wi-Fi, Contact/vCard, Phone, SMS, Email) encoded in the standard formats every phone camera understands |
| **Customise** | Live preview · caption under the code · **rich colour picker** for QR & background (SV square + hue ring, HSV/RGB sliders, hex input, live contrast verdict, recent colours) plus quick presets · error-correction L/M/Q/H · centre logo embedding (auto-raises correction to H) · 512/1024/2048 px export |
| **Print — any printer** | Native system print dialog (AirPrint, Android print service, USB, Wi-Fi, cloud, Save-as-PDF) · Bluetooth ESC/POS thermal (58/80 mm) · Wi-Fi ESC/POS over TCP port 9100 |
| **Print layouts** | One large QR, or grid sheets (2×2, 2×3, 3×4, 4×6) with cut guides for labels & handouts; paper sizes A4/A5/Letter/100×150 mm label/80 mm roll |
| **Export** | Save PNG to the photo gallery, share via the system share sheet |
| **History** | Every created/printed/shared code is saved locally — tap to re-edit or print again |
| **SaaS workspaces** | Each store/branch is a workspace with its own assets, team, brand and usage; switch instantly from the app bar |
| **Plans (Free/Pro/Team)** | Per-workspace tiers ($0/$12/$29) with enforced limits: monthly creations, batch size, seats, workspaces — upgrade flow built in |
| **Batch labels** | Paste a catalogue list (`Caption \| payload` or CSV) → generate & save all labels → print as an A4 label sheet or sequential thermal labels |
| **Templates & brand** | Retail templates (product label, shelf tag, hang tag, asset tag…) + saved brand colours applied in one tap; premium templates/badges gated by plan |
| **Insights dashboard** | Real usage analytics from in-app events: creations this month vs plan, prints/shares/saves/batches, codes by type, recent activity, CSV export (Pro+) |
| **Team & roles** | Owner/admin/designer/printer/viewer members with seat limits and email invites |
| **API & webhooks (Team)** | `qp_live_…` API keys, webhook URL + test events for POS/ERP automation |
| **Login & accounts** | Premium login/sign-up gate — Supabase Auth (email + password) when configured, on-device accounts otherwise; admins get all features unlocked |
| **Admin console** | Admins only: every user, Free vs Paid counts, plan distribution, workspaces, QR/print totals, new signups (7d), recent activity — plus per-user plan/admin/delete actions |
| **Printers tab** | Bluetooth scanning, remembered printer, Wi-Fi printer setup, one-tap test pages |
| **UX** | Material 3, light + dark themes, works offline, no account needed |
| **Premium 3D-motion UI** | Custom QRPress logo & app icons · Midnight Ink/Iris/Azure/Coral palette · bundled Sora + Inter type · mesh-gradient & dot-grid textures · layered glassy cards · QR card that tilts in 3D toward your pointer (and floats) · gradient CTAs · animated tab/dashboard transitions |

## 🖼️ Screenshots

| Create a QR code | Print options | Printer setup |
| --- | --- | --- |
| ![Create](docs/screenshots/01-create-qr.png) | ![Print options](docs/screenshots/02-print-options.png) | ![Printers](docs/screenshots/03-printers.png) |
| Start from a retail template, preview updates live. | System, Bluetooth or Wi-Fi thermal printing with paper & layout choices. | Scan for BLE printers, save Wi-Fi printers, print test pages. |

| Batch labels | Insights | Workspace, team & plans |
| --- | --- | --- |
| ![Batch](docs/screenshots/04-batch-labels.png) | ![Insights](docs/screenshots/05-insights.png) | ![Workspace](docs/screenshots/06-workspace.png) |
| Paste a catalogue → hundreds of labels in one print job. | Plan usage + real print/create analytics per workspace. | Workspaces, brand, roles, subscriptions, API keys. |

<p align="center">
  <img src="docs/screenshots/07-color-picker.png" width="620" alt="Rich colour picker with SV square, hue ring, sliders and hex input">
</p>
<p align="center"><i>Rich colour picker — pick any colour for QR or background, with live contrast checking so codes always scan.</i></p>

<p align="center">
  <img src="docs/screenshots/08-login.png" width="620" alt="QRPress login screen">
</p>
<p align="center"><i>Login gate — Supabase Auth in production, on-device accounts for the local demo (seeded admin included).</i></p>

<p align="center">
  <img src="docs/screenshots/09-admin.png" width="860" alt="Admin console with user, plan and usage statistics">
</p>
<p align="center"><i>Admin console — users, Free vs Paid, assets, prints and activity across every workspace.</i></p>

## 🖨️ Supported printers

| Printer type | How QRPress prints to it |
| --- | --- |
| Any Wi-Fi / USB / Bluetooth / AirPrint / cloud printer | The phone's native print dialog — pick any printer the OS knows (incl. “Save as PDF”) |
| Bluetooth thermal label/receipt printers (58 mm / 80 mm) | Direct ESC/POS raster over BLE, with caption + auto-cut |
| Wi-Fi network thermal printers | Direct ESC/POS over a raw TCP socket (port 9100) |

---

## 🚀 Quick start

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) **≥ 3.19** (Dart ≥ 3.3)
- For Android device/emulator builds: [Android SDK](https://developer.android.com/studio) (via Android Studio)
- For iOS builds: macOS + Xcode, and [CocoaPods](https://cocoapods.org)

### Run it

```bash
git clone https://github.com/<your-username>/qrpress.git
cd qrpress
flutter pub get
flutter run                  # connected phone or emulator
```

Preview in a browser (UI + QR generation + browser printing):

```bash
flutter run -d chrome
```

> The web preview is for trying the UI. Bluetooth/Wi-Fi thermal printing,
> gallery saving and AirPrint are native mobile features — run on Android
> or iOS for the full experience.

### Build release versions

```bash
flutter build apk --release          # Android APK
flutter build appbundle --release    # Android App Bundle (Play Store)
flutter build ios --release          # iOS — then archive/sign in Xcode
flutter build web --release          # Web preview build
```

Release notes:

- **Android:** `applicationId` is `com.qrpress.app` in
  `android/app/build.gradle.kts` — change it to your own domain before
  publishing (Play Console IDs are permanent). Add a signing config for
  Play Store uploads (the template currently signs with the debug key).
- **iOS:** set your Team ID/signing in Xcode (`ios/Runner.xcworkspace`).
  AirPrint requires a physical device.

---

## 🌐 Deploy anywhere — Vercel (web) + Supabase (backend)

QRPress ships with one-click Vercel config (`vercel.json` +
`tool/vercel-build.sh`, which installs Flutter in the build and produces
`build/web`) and a deploy-ready Supabase backend (`backend/`).

> ✅ **Deployed & live:** production at
> **[qrpress-omega.vercel.app](https://qrpress-omega.vercel.app)** (Vercel
> project `qrpress`, auto-deploys on every push to `main`), backed by the
> Supabase project `qrpress` in **South Asia (Mumbai) · ap-south-1**
> ([ljzemweyjutishrgsnjg.supabase.co](https://ljzemweyjutishrgsnjg.supabase.co))
> with schema, RLS, storage bucket and admin policies applied. Vercel env
> vars `SUPABASE_URL`, `SUPABASE_ANON_KEY` (publishable) and `ADMIN_EMAIL`
> are configured, so the live app runs in full Supabase Auth mode.
> To deploy your own instance, follow the steps below (or
> [`docs/DEPLOYMENT.md`](docs/DEPLOYMENT.md)).

1. **Vercel:** import this repo at [vercel.com/new](https://vercel.com/new)
   → framework *Other*, root `./` → Deploy. Every push to `main`
   auto-deploys. (First build takes ~5 min while Flutter downloads.)
2. **Supabase:** create a project → paste
   [`backend/supabase/schema.sql`](backend/supabase/schema.sql) into the
   SQL editor → enable Auth (Email OTP/Google) → create the private
   `org-assets` storage bucket → copy Project URL + anon key.
3. **Connect:** add `SUPABASE_URL` / `SUPABASE_ANON_KEY` as Vercel env
   vars and redeploy (the build script forwards them via `--dart-define`).

Full step-by-step (env vars, custom domain, troubleshooting, and the
auth/sync integration checklist): **[docs/DEPLOYMENT.md](docs/DEPLOYMENT.md)** ·
Backend details: [`backend/README.md`](backend/README.md).

---

## 🔧 Setup guide

### 1 · System printers (any printer) — no setup

1. On the **Create** tab, enter content and tap **Print QR code**.
2. Choose **System**, a paper size and a layout (single or grid).
3. Tap **Print** — the native dialog opens (AirPrint on iOS, system print
   service on Android). Pick any Wi-Fi/USB/Bluetooth/cloud printer, or
   “Save as PDF”.

### 2 · Bluetooth thermal printer (58/80 mm)

1. Switch the printer on and make sure it is in pairing/discoverable range.
   (Some models must be *unpaired* in Android Settings first so the app can
   connect directly.)
2. Open the **Printers** tab → choose paper width (58 or 80 mm) → **Scan
   for printers** → tap your printer. It's remembered for next time.
3. Use **Print Bluetooth test page** to verify, then print from the
   Create tab (destination: **Bluetooth**).

Permissions (already included in [`android/app/src/main/AndroidManifest.xml`](android/app/src/main/AndroidManifest.xml)
and [`ios/Runner/Info.plist`](ios/Runner/Info.plist)): Bluetooth
scan/connect, location on older Android, photo-library access.

### 3 · Wi-Fi thermal printer (port 9100)

1. Print the printer's network/config page (usually a long-press of the
   feed button on power-up) to find its **IP address**.
2. **Printers** tab → enter IP + port (default `9100`) → **Save** →
   **Print Wi-Fi test page**.
3. The phone and printer must be on the same Wi-Fi network.

### 4 · Regenerating platform folders (optional)

`android/`, `ios/` and `web/` are committed. If you ever regenerate them,
re-apply the permissions above from the committed manifests:

```bash
flutter create --platforms=android,ios,web --project-name qrpress .
```

---

## 🧭 Usage

| Type | Encoded as | Notes |
| --- | --- | --- |
| Text | raw text | Any message |
| Web link | `https://…` | Scheme added automatically |
| Wi-Fi | `WIFI:T:WPA;S:…;P:…;;` | Open/hidden networks; special chars escaped |
| Contact | vCard 3.0 | Name, organisation, phone, email, website |
| Phone | `tel:…` | Formatting characters stripped |
| SMS | `SMSTO:…` | Optional message |
| Email | `mailto:…?subject=&body=` | Subject/body URL-encoded |

Tips for scannable prints: keep a quiet zone (the app adds one), print at
1024/2048 px, raise error correction to **Q/H** for small or damaged
prints, and avoid low-contrast colour pairs (the app warns you).

### SaaS quick tour

1. **Workspaces** — the subtitle under “QRPress” shows the active
   workspace (e.g. *My Store · Free*). Tap the swap icon to switch or
   create a workspace per store/branch (Workspace tab).
2. **Plans** — Free (50 creations/mo, 25-row batches, 1 seat) → Pro
   ($12/workspace/mo: logo embedding, premium templates, brand profiles,
   1,000 creations, 500-row batches) → Team ($29: unlimited creations,
   15 seats, API keys + webhooks). Locked features open the upgrade
   dialog; the checkout is a demo seam for Stripe (see
   [`docs/SAAS_ARCHITECTURE.md`](docs/SAAS_ARCHITECTURE.md)).
3. **Batch** — paste `Caption | https://…` lines (or CSV) from your
   catalogue, pick a label template/layout, then *Generate & save*,
   *Print label sheet* (system printers) or *Thermal labels* (saved
   Bluetooth/Wi-Fi printer, one label after another).
4. **Templates & brand** — start from a retail template on Create;
   save your brand colours in Workspace → Brand profile and apply them
   in one tap under Customise.
5. **Insights** — plan usage meter, prints/shares/batches, codes by type
   and recent activity, all from real in-app usage events. Export CSV
   on Pro+.
6. **Team/API** — invite staff with roles (Workspace → Team); Team plans
   can generate `qp_live_…` API keys and register a webhook URL.
7. **Backend** — deploy `backend/supabase/schema.sql` (multi-tenant
   Postgres + RLS) to go cloud-synced; steps in
   [`backend/README.md`](backend/README.md). Pricing/GTM rationale:
   [`docs/PRICING.md`](docs/PRICING.md).

---

## 🏗️ Project structure

```
lib/
  main.dart                      App entry, Material 3 theme (light/dark)
  models/qr_models.dart          QrContentType, QrErrorLevel, QrEntry (+workspaceId), PrintLayout, SavedPrinter
  models/saas_models.dart        PlanTier/limits, Workspace, roles, TeamMember, BrandProfile, analytics events, QrTemplate, ApiKeyRecord
  services/
    qr_payload_service.dart      Standard payload encoders + validation (Wi-Fi, vCard, SMSTO, tel:, mailto:)
    qr_render_service.dart       Widget-free QR → PNG rendering (history & test prints)
    system_print_service.dart    PDF generation (single, grid sheets, batch) + native print dialog
    thermal_printer_service.dart ESC/POS raster builder, BLE printing, TCP printing
    batch_service.dart           Catalogue-line parser + label-sheet chunking
    template_service.dart        Retail-first template library (tier-gated)
    saas_store.dart              Local-first SaaS store: workspaces/plans/team/brand/API keys/usage events
    auth_service.dart            Supabase Auth + on-device accounts, seeded local admin, plan application
    sync_service.dart            Idempotent cloud push (assets/events) + admin queries (Supabase mode)
    app_config.dart              --dart-define config: Supabase keys, admin allowlist, local admin defaults
    tcp_print(+_io/_stub).dart   Conditional raw-socket printing (native only)
    file_io(+_io/_stub).dart     Conditional file/gallery helpers (native vs web)
    storage_service.dart         History + last-used printer (SharedPreferences)
  widgets/
    qr_preview_widget.dart       Live preview with nested capture boundaries, thumbnails
    print_options_sheet.dart     Print sheet: System / Bluetooth / Wi-Fi destinations
    rich_color_picker.dart       HSV square + hue ring + RGB/hex picker with contrast verdict
    design_widgets.dart          Logo, mesh/texture background, premium cards, 3D tilt/float, gradient buttons
  theme/app_theme.dart           Design system: palette, Sora/Inter type scale, component themes
    upgrade_dialog.dart          Paywall + demo-checkout dialogs (Stripe seam)
  screens/
    home_screen.dart             Tab shell (Create · Batch · History · Insights · Workspace) + workspace switcher
    create_qr_screen.dart        Templates, form, customisation, export / share / print (plan-gated)
    batch_screen.dart            Batch label generation + sheet/thermal batch printing
    history_screen.dart          Saved codes per workspace, reprint
    dashboard_screen.dart        Usage meters, analytics, CSV export
    workspace_screen.dart        Profile/brand, team invites, plans, API keys/webhooks, backup export
    printers_screen.dart         Printer discovery/setup + test pages
    login_screen.dart            Premium sign-in / create-account gate
    admin_screen.dart            Admin console: users, plans, workspaces, activity (admins only)
android/  ios/  web/             Platform projects (permissions pre-configured)
backend/supabase/schema.sql      Multi-tenant Postgres + RLS (deploy-ready SaaS backend)
docs/                            SAAS_ARCHITECTURE.md · PRICING.md · screenshots/
test/                            Payload, ESC/POS, batch, plans, SaaS-store & auth tests (29 tests)
```

### How printing works

1. **System (any printer)** — the QR image is placed into a generated PDF
   (`pdf` package) and handed to the OS print framework (`printing`
   package). You pick the actual printer in the native dialog, so Wi-Fi,
   USB, Bluetooth, AirPrint and cloud printers all work with zero
   per-printer code.
2. **Bluetooth / Wi-Fi thermal** — the QR PNG is converted to a 1-bit
   raster (384 dots for 58 mm, 576 for 80 mm paper at 203 dpi) and sent as
   ESC/POS `GS v 0` bytes: BLE writes are chunked to 180 bytes for MTU
   safety; Wi-Fi uses a raw socket to port 9100. Dark-background codes are
   polarity-corrected so modules print black-on-white. A caption, feed
   and auto-cut finish the job.

### Development

```bash
flutter analyze     # static checks
flutter test        # 29 unit tests (payloads, ESC/POS, batch, plans/store, auth)
flutter run -d chrome   # quick web preview while developing UI
```

## 🛠️ Troubleshooting

| Symptom | Fix |
| --- | --- |
| Code won't scan after printing | Bigger print size, error correction Q/H, high contrast, 1024/2048 px export |
| Bluetooth printer not found | Printer on & nearby; grant Bluetooth (and Location on older Android) permission; unpair it in system settings |
| Wi-Fi printer unreachable | Same Wi-Fi network; confirm IP/port from the printer's config page |
| iOS shows no AirPrint printers | Use a physical device; printer must support AirPrint on the same network |

## 🗺️ Roadmap ideas

- Supabase Auth + cloud sync and real Stripe Checkout (schema & seams are in — see `docs/SAAS_ARCHITECTURE.md`)
- Batch from a CSV *file* upload; Shopify/WooCommerce catalogue import → label run
- QR scanner tab (scan a shelf label → open product/asset → reprint)
- Cloud-printer presets and per-preset paper sizes
- Home-screen widgets / share-sheet extension

## 🤝 Contributing

Issues and pull requests are welcome. Please run `flutter analyze` and
`flutter test` before submitting, and keep platform-specific code behind
the existing conditional-import helpers (`file_io`, `tcp_print`) so the
web preview keeps compiling.

## 📄 Licence

MIT — see [LICENSE](LICENSE). Printed QR codes are yours.
