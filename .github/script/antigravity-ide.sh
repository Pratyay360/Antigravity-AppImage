#!/usr/bin/env bash
set -euo pipefail

# Builds the Antigravity-IDE AppImage locally.
# Dependencies: curl, jq, wget, imagemagick (convert), zsync, file
# linuxdeploy is downloaded automatically if not on PATH.

APP_ID="antigravity-ide"
APP_NAME="Antigravity-IDE"
OUT_NAME="Antigravity-IDE-x86_64.AppImage"
METADATA_URL="https://antigravity-ide-auto-updater-974169037036.us-central1.run.app/releases"

workdir="$(mktemp -d)"
cleanup() { rm -rf "$workdir"; }
trap cleanup EXIT

echo "==> Resolving latest Antigravity-IDE release..."
metadata="$(curl -fsSL "$METADATA_URL")"
version="$(echo "$metadata" | jq -r '.[0].version')"
execution_id="$(echo "$metadata" | jq -r '.[0].execution_id')"
if [ -z "$version" ] || [ "$version" = "null" ] || [ -z "$execution_id" ] || [ "$execution_id" = "null" ]; then
  echo "Error: failed to resolve Antigravity-IDE release metadata" >&2
  exit 1
fi

package_url="https://edgedl.me.gvt1.com/edgedl/release2/j0qc3/antigravity/stable/${version}-${execution_id}/linux-x64/Antigravity%20IDE.tar.gz"
echo "==> Downloading Antigravity-IDE ${version} (${execution_id})"
wget -q -O "$workdir/antigravity-ide.tar.gz" "$package_url"

echo "==> Preparing AppDir..."
mkdir -p "$workdir/AppDir"
tar -xzf "$workdir/antigravity-ide.tar.gz" --strip-components=1 -C "$workdir/AppDir/"

icon_src="$(find "$workdir/AppDir" -maxdepth 2 -name '*.png' | head -1 || true)"
if [ -n "$icon_src" ]; then
  convert "$icon_src" -resize 256x256 "$workdir/AppDir/${APP_ID}.png"
else
  convert -size 256x256 xc:royalblue \
    -fill white -gravity center -pointsize 48 -annotate 0 "AG" \
    "$workdir/AppDir/${APP_ID}.png"
fi

cat > "$workdir/AppDir/${APP_ID}.desktop" <<EOF
[Desktop Entry]
Name=${APP_NAME}
Exec=${APP_ID} %F
Icon=${APP_ID}
Type=Application
Categories=Development;IDE;TextEditor;
StartupNotify=true
EOF

cat > "$workdir/custom-AppRun" <<'APPRUN'
#!/bin/bash
HERE="$(dirname "$(readlink -f "$0")")"
exec "$HERE/antigravity-ide" "$@"
APPRUN
chmod +x "$workdir/custom-AppRun"

linuxdeploy="${LINUXDEPLOY:-}"
if [ -z "$linuxdeploy" ]; then
  if command -v linuxdeploy-x86_64.AppImage >/dev/null 2>&1; then
    linuxdeploy="$(command -v linuxdeploy-x86_64.AppImage)"
  else
    echo "==> Downloading linuxdeploy..."
    wget -q -O "$workdir/linuxdeploy.AppImage" \
      "https://github.com/linuxdeploy/linuxdeploy/releases/download/1-alpha-20251107-1/linuxdeploy-x86_64.AppImage"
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
