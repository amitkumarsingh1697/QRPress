#!/usr/bin/env bash
# QRPress Vercel build: installs the Flutter SDK (Linux) then builds web.
# Vercel builders have no Flutter preinstalled, so we fetch the official
# stable tarball into /tmp (cached between deploys on warm builders).
set -euo pipefail

FLUTTER_VERSION="${FLUTTER_VERSION:-3.50.1}"

case "$(uname -m)" in
  x86_64|amd64)   FLUTTER_ARCH="x64" ;;
  arm64|aarch64)
    echo "Flutter Linux arm64 tarballs are not published for this release; Vercel builders are x86_64." >&2
    exit 1 ;;
  *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

# Upstream naming: the Linux x64 archive has no arch segment
# (flutter_linux_<version>-stable.tar.xz) — verified against releases_linux.json.
SDK_ROOT="/tmp/flutter-${FLUTTER_VERSION}-${FLUTTER_ARCH}"
if [ ! -x "$SDK_ROOT/flutter/bin/flutter" ]; then
  echo "Downloading Flutter $FLUTTER_VERSION (linux-$FLUTTER_ARCH)…"
  curl -fsSL \
    "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" \
    -o /tmp/flutter.tar.xz
  rm -rf /tmp/flutter "$SDK_ROOT"
  tar -xJf /tmp/flutter.tar.xz -C /tmp
  mv /tmp/flutter "$SDK_ROOT"
fi

export PATH="$SDK_ROOT/bin:$PATH"
# Flutter extracted from tarball trips git's dubious-ownership check when
# the builder runs as root — bless the SDK (and project) directories.
git config --global --add safe.directory "$SDK_ROOT" >/dev/null 2>&1 || true
git config --global --add safe.directory "$PWD" >/dev/null 2>&1 || true
export CI=true
flutter config --no-analytics >/dev/null 2>&1 || true

flutter pub get
flutter build web --release \
  --dart-define=SUPABASE_URL="${SUPABASE_URL:-}" \
  --dart-define=SUPABASE_ANON_KEY="${SUPABASE_ANON_KEY:-}" \
  --dart-define=ADMIN_EMAIL="${ADMIN_EMAIL:-}"

echo "QRPress web build ready in build/web"
