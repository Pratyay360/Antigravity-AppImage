#!/usr/bin/env bash
set -euo pipefail

# Builds the Antigravity (app) AppImage locally.
# Dependencies: curl, jq, wget, imagemagick (convert), zsync, file
# linuxdeploy is downloaded automatically if not on PATH.

APP_ID="antigravity"
APP_NAME="AntiGravity"
OUT_NAME="AntiGravity-x86_64.AppImage"
API_URL="https://antigravity-auto-updater-974169037036.us-central1.run.app/api/update/linux-x64/stable/latest"

workdir="$(mktemp -d)"
cleanup() { rm -rf "$workdir"; }
trap cleanup EXIT

echo "==> Fetching latest Antigravity release..."
tarball_url="$(curl -fsSL "$API_URL" | jq -r '.url')"
if [ -z "$tarball_url" ] || [ "$tarball_url" = "null" ]; then
  echo "Error: failed to resolve Antigravity tarball URL" >&2
  exit 1
fi

echo "==> Downloading $tarball_url"
wget -q -O "$workdir/antigravity.tar.gz" "$tarball_url"

echo "==> Preparing AppDir..."
mkdir -p "$workdir/AppDir/usr/bin"
tar -xzf "$workdir/antigravity.tar.gz" -C "$workdir/AppDir/usr/bin/" --strip-components=1

convert -size 256x256 xc:royalblue \
  -fill white -gravity center -pointsize 48 -annotate 0 "AG" \
  "$workdir/AppDir/${APP_ID}.png"

cat > "$workdir/AppDir/${APP_ID}.desktop" <<EOF
[Desktop Entry]
Name=${APP_NAME}
Exec=${APP_ID} %U
Icon=${APP_ID}
Type=Application
Categories=Development;IDE;Utility;
StartupNotify=true
EOF

cat > "$workdir/custom-AppRun" <<'APPRUN'
#!/bin/bash
HERE="$(dirname "$(readlink -f "$0")")"
exec "$HERE/usr/bin/antigravity" "$@"
APPRUN
chmod +x "$workdir/custom-AppRun"

linuxdeploy="${LINUXDEPLOY:-}"
if [ -z "$linuxdeploy" ]; then
  if command -v linuxdeploy-x86_64.AppImage >/dev/null 2>&1; then
    linuxdeploy="$(command -v linuxdeploy-x86_64.AppImage)"
  else
    echo "==> Downloading linuxdeploy..."
    wget -q -O "$workdir/linuxdeploy.AppImage" \
      "https://github.com/linuxdeploy/linuxdeploy/releases/download/continuous/linuxdeploy-x86_64.AppImage"
    chmod +x "$workdir/linuxdeploy.AppImage"
    linuxdeploy="$workdir/linuxdeploy.AppImage"
  fi
fi

echo "==> Building AppImage..."
(
  cd "$workdir"
  APPIMAGE_EXTRACT_AND_RUN=1 "$linuxdeploy" \
    --appdir AppDir \
    --desktop-file "AppDir/${APP_ID}.desktop" \
    --icon-file "AppDir/${APP_ID}.png" \
    --custom-apprun custom-AppRun \
    --output appimage
)

out="$(find "$workdir" -maxdepth 1 -type f -name '*.AppImage' | head -n 1)"
if [ -z "$out" ]; then
  echo "Error: no AppImage was produced" >&2
  exit 1
fi
cp "$out" "$OUT_NAME"
echo "==> Built $OUT_NAME"
