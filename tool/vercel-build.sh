#!/usr/bin/env bash
# QRPress Vercel build: installs the Flutter SDK (Linux) then builds web.
# Vercel builders have no Flutter preinstalled, so we fetch the official
# stable tarball into /tmp (cached between deploys on warm builders).
set -euo pipefail

FLUTTER_VERSION="${FLUTTER_VERSION:-3.50.1}"

case "$(uname -m)" in
  x86_64|amd64)   FLUTTER_ARCH="x64" ;;
  arm64|aarch64)  FLUTTER_ARCH="arm64" ;;
  *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

SDK_ROOT="/tmp/flutter-${FLUTTER_VERSION}-${FLUTTER_ARCH}"
if [ ! -x "$SDK_ROOT/flutter/bin/flutter" ]; then
  echo "Downloading Flutter $FLUTTER_VERSION (linux-$FLUTTER_ARCH)…"
  curl -fsSL \
    "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_ARCH}-${FLUTTER_VERSION}-stable.tar.xz" \
    -o /tmp/flutter.tar.xz
  rm -rf /tmp/flutter "$SDK_ROOT"
  tar -xJf /tmp/flutter.tar.xz -C /tmp
  mv /tmp/flutter "$SDK_ROOT"
fi

export PATH="$SDK_ROOT/flutter/bin:$PATH"
flutter config --no-analytics >/dev/null 2>&1 || true

flutter pub get
flutter build web --release \
  --dart-define=SUPABASE_URL="${SUPABASE_URL:-}" \
  --dart-define=SUPABASE_ANON_KEY="${SUPABASE_ANON_KEY:-}" \
  --dart-define=ADMIN_EMAIL="${ADMIN_EMAIL:-}"

echo "QRPress web build ready in build/web"
