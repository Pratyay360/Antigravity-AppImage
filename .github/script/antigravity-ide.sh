#!/usr/bin/env bash
set -euo pipefail

# Builds the Antigravity-IDE AppImage.
# Dependencies: curl, jq, wget, imagemagick (magick/convert), file
# Optional env vars:
#   APP_VERSION         Override release version from metadata
#   EXECUTION_ID        Override execution_id from metadata
#   OUT_NAME            Output AppImage path (default: Antigravity-IDE-x86_64.AppImage)
#   UPDATE_INFORMATION  AppImage update-information string embedded by linuxdeploy
#   LINUXDEPLOY         Path to an existing linuxdeploy AppImage

APP_ID="antigravity-ide"
APP_NAME="Antigravity-IDE"
OUT_NAME="${OUT_NAME:-Antigravity-IDE-x86_64.AppImage}"
METADATA_URL="https://antigravity-ide-auto-updater-974169037036.us-central1.run.app/releases"

workdir="$(mktemp -d)"
cleanup() { rm -rf "$workdir"; }
trap cleanup EXIT

im_convert() {
  if command -v magick >/dev/null 2>&1; then
    magick "$@"
  else
    convert "$@"
  fi
}

version="${APP_VERSION:-}"
execution_id="${EXECUTION_ID:-}"

if [ -z "$version" ] || [ -z "$execution_id" ]; then
  echo "==> Resolving latest Antigravity-IDE release..."
  metadata="$(curl -fsSL "$METADATA_URL")"
  version="$(echo "$metadata" | jq -r '.[0].version')"
  execution_id="$(echo "$metadata" | jq -r '.[0].execution_id')"
fi

if [ -z "$version" ] || [ "$version" = "null" ] || [ -z "$execution_id" ] || [ "$execution_id" = "null" ]; then
  echo "Error: failed to resolve Antigravity-IDE release metadata" >&2
  exit 1
fi

package_url="https://edgedl.me.gvt1.com/edgedl/release2/j0qc3/antigravity/stable/${version}-${execution_id}/linux-x64/Antigravity%20IDE.tar.gz"
echo "==> Downloading Antigravity-IDE ${version} (${execution_id})"
wget -q -O "$workdir/antigravity-ide.tar.gz" "$package_url"

echo "==> Preparing AppDir..."
mkdir -p "$workdir/AppDir/usr/bin"
tar -xzf "$workdir/antigravity-ide.tar.gz" --strip-components=1 -C "$workdir/AppDir/usr/bin/"

icon_src=""
for candidate in \
  "$workdir/AppDir/usr/bin/resources/app/resources/linux/code.png" \
  "$workdir/AppDir/usr/bin/resources/app/extensions/agy/img/logo.png"; do
  if [ -f "$candidate" ]; then
    icon_src="$candidate"
    break
  fi
done
if [ -z "$icon_src" ]; then
  icon_src="$(find "$workdir/AppDir/usr/bin" -maxdepth 4 -name '*.png' | head -n 1 || true)"
fi

if [ -n "$icon_src" ]; then
  im_convert "$icon_src" -resize 256x256 "$workdir/AppDir/${APP_ID}.png"
else
  im_convert -size 256x256 xc:royalblue \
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
exec "$HERE/usr/bin/antigravity-ide" "$@"
APPRUN
chmod +x "$workdir/custom-AppRun"

linuxdeploy="${LINUXDEPLOY:-}"
if [ -n "$linuxdeploy" ]; then
  linuxdeploy="$(readlink -f "$linuxdeploy")"
elif command -v linuxdeploy-x86_64.AppImage >/dev/null 2>&1; then
  linuxdeploy="$(command -v linuxdeploy-x86_64.AppImage)"
else
  echo "==> Downloading linuxdeploy..."
  mkdir -p "$workdir/tools"
  wget -q -O "$workdir/tools/linuxdeploy.AppImage" \
    "https://github.com/linuxdeploy/linuxdeploy/releases/download/continuous/linuxdeploy-x86_64.AppImage"
  chmod +x "$workdir/tools/linuxdeploy.AppImage"
  linuxdeploy="$workdir/tools/linuxdeploy.AppImage"
fi

echo "==> Building AppImage..."
(
  cd "$workdir"
  export APPIMAGE_EXTRACT_AND_RUN=1
  if [ -n "${UPDATE_INFORMATION:-}" ]; then
    export UPDATE_INFORMATION
  fi
  "$linuxdeploy" \
    --appdir AppDir \
    --desktop-file "AppDir/${APP_ID}.desktop" \
    --icon-file "AppDir/${APP_ID}.png" \
    --custom-apprun custom-AppRun \
    --output appimage
)

out="$(find "$workdir" -maxdepth 1 -type f -name '*.AppImage' ! -name 'linuxdeploy*.AppImage' | head -n 1)"
if [ -z "$out" ]; then
  echo "Error: no AppImage was produced" >&2
  exit 1
fi

mkdir -p "$(dirname "$OUT_NAME")"
cp "$out" "$OUT_NAME"
chmod +x "$OUT_NAME"
echo "==> Built $OUT_NAME"
