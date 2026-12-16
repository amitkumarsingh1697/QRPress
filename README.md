# 📷 QRPress

**Generate QR codes. Print them on any printer.**

![Flutter](https://img.shields.io/badge/Flutter-3.19%2B-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.3%2B-0175C2?logo=dart&logoColor=white)
![Android](https://img.shields.io/badge/Android-supported-3DDC84?logo=android&logoColor=black)
![iOS](https://img.shields.io/badge/iOS-supported-black?logo=apple&logoColor=white)
![Web preview](https://img.shields.io/badge/Web-preview%20included-0F766E)
![License](https://img.shields.io/badge/License-MIT-green)

QRPress is a Flutter app for Android & iOS that creates QR codes in seconds
— text, links, Wi-Fi, contacts, phone, SMS and email — styles them with
colours, captions and a centre logo, then prints them on **almost any
printer**: your phone's system/AirPrint printers, Bluetooth thermal label
printers, or Wi-Fi network thermal printers.

<p align="center">
  <img src="docs/screenshots/01-create-qr.png" width="860" alt="QRPress create screen with a live QR preview">
</p>

---

## ✨ Features

| Area | Highlights |
| --- | --- |
| **Create** | 7 content types (Text, Web link, Wi-Fi, Contact/vCard, Phone, SMS, Email) encoded in the standard formats every phone camera understands |
| **Customise** | Live preview · caption under the code · foreground/background colours (with low-contrast warning) · error-correction L/M/Q/H · centre logo embedding (auto-raises correction to H) · 512/1024/2048 px export |
| **Print — any printer** | Native system print dialog (AirPrint, Android print service, USB, Wi-Fi, cloud, Save-as-PDF) · Bluetooth ESC/POS thermal (58/80 mm) · Wi-Fi ESC/POS over TCP port 9100 |
| **Print layouts** | One large QR, or grid sheets (2×2, 2×3, 3×4, 4×6) with cut guides for labels & handouts; paper sizes A4/A5/Letter/100×150 mm label/80 mm roll |
| **Export** | Save PNG to the photo gallery, share via the system share sheet |
| **History** | Every created/printed/shared code is saved locally — tap to re-edit or print again |
| **Printers tab** | Bluetooth scanning, remembered printer, Wi-Fi printer setup, one-tap test pages |
| **UX** | Material 3, light + dark themes, works offline, no account needed |

## 🖼️ Screenshots

| Create a QR code | Print options | Printer setup |
| --- | --- | --- |
| ![Create](docs/screenshots/01-create-qr.png) | ![Print options](docs/screenshots/02-print-options.png) | ![Printers](docs/screenshots/03-printers.png) |
| Pick a type, type, done — preview updates live. | System, Bluetooth or Wi-Fi thermal printing with paper & layout choices. | Scan for BLE printers, save Wi-Fi printers, print test pages. |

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

---

## 🏗️ Project structure

```
lib/
  main.dart                      App entry, Material 3 theme (light/dark)
  models/qr_models.dart          QrContentType, QrErrorLevel, QrEntry, PrintLayout, SavedPrinter
  services/
    qr_payload_service.dart      Standard payload encoders + validation (Wi-Fi, vCard, SMSTO, tel:, mailto:)
    qr_render_service.dart       Widget-free QR → PNG rendering (history & test prints)
    system_print_service.dart    PDF generation + native print dialog (any OS printer)
    thermal_printer_service.dart ESC/POS raster builder, BLE printing, TCP printing
    tcp_print(+_io/_stub).dart   Conditional raw-socket printing (native only)
    file_io(+_io/_stub).dart     Conditional file/gallery helpers (native vs web)
    storage_service.dart         History + last-used printer (SharedPreferences)
  widgets/
    qr_preview_widget.dart       Live preview with nested capture boundaries, thumbnails
    print_options_sheet.dart     Print sheet: System / Bluetooth / Wi-Fi destinations
  screens/
    home_screen.dart             Tab shell (Create · History · Printers)
    create_qr_screen.dart        Form, customisation, export / share / print
    history_screen.dart          Saved codes, reprint
    printers_screen.dart         Printer discovery/setup + test pages
android/  ios/  web/             Platform projects (permissions pre-configured)
docs/screenshots/                README screenshots
test/                            Payload + ESC/POS unit tests (16 tests)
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
flutter test        # 16 unit tests (payload encoders + ESC/POS builder)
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

- QR scanner tab (scan → save to history → reprint)
- Batch generation from CSV (many codes → one print job / label sheet)
- Cloud-printer presets and per-preset paper sizes
- Home-screen widgets / share-sheet extension

## 🤝 Contributing

Issues and pull requests are welcome. Please run `flutter analyze` and
`flutter test` before submitting, and keep platform-specific code behind
the existing conditional-import helpers (`file_io`, `tcp_print`) so the
web preview keeps compiling.

## 📄 Licence

MIT — see [LICENSE](LICENSE). Printed QR codes are yours.
