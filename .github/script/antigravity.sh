#!/usr/bin/env bash
set -euo pipefail

# Builds the Antigravity (app) AppImage.
# Dependencies: curl, jq, wget, imagemagick (magick/convert), file
# Optional env vars:
#   OUT_NAME            Output AppImage path (default: AntiGravity-x86_64.AppImage)
#   UPDATE_INFORMATION  AppImage update-information string embedded by linuxdeploy
#   LINUXDEPLOY         Path to an existing linuxdeploy AppImage
#   GITHUB_OUTPUT       If set, writes release_tag and product_version outputs

APP_ID="antigravity"
APP_NAME="AntiGravity"
OUT_NAME="${OUT_NAME:-AntiGravity-x86_64.AppImage}"
API_URL="https://antigravity-auto-updater-974169037036.us-central1.run.app/api/update/linux-x64/stable/latest"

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

extract_asar_icon() {
  local asar_path="$1"
  local dest_path="$2"
  command -v python3 >/dev/null 2>&1 || return 1
  [ -f "$asar_path" ] || return 1

  python3 - "$asar_path" "$dest_path" <<'PY'
import json
import struct
import sys

asar_path, dest_path = sys.argv[1], sys.argv[2]
with open(asar_path, "rb") as f:
    _, header_size, _, slen = struct.unpack("<4I", f.read(16))
    header = json.loads(f.read(slen).decode("utf-8"))
    info = header.get("files", {}).get("icon.png")
    if not info or "offset" not in info or "size" not in info:
        sys.exit(1)
    data_start = 8 + header_size
    f.seek(data_start + int(info["offset"]))
    with open(dest_path, "wb") as out:
        out.write(f.read(int(info["size"])))
PY
}

echo "==> Fetching latest Antigravity release..."
metadata="$(curl -fsSL "$API_URL")"
tarball_url="$(echo "$metadata" | jq -r '.url')"
product_version="$(echo "$metadata" | jq -r '.productVersion // .name // empty')"
sha256hash="$(echo "$metadata" | jq -r '.sha256hash // empty')"

if [ -z "$tarball_url" ] || [ "$tarball_url" = "null" ]; then
  echo "Error: failed to resolve Antigravity tarball URL" >&2
  exit 1
fi

if [ -n "${GITHUB_OUTPUT:-}" ]; then
  echo "release_tag=$(date +'%Y.%m.%d')" >> "$GITHUB_OUTPUT"
  echo "product_version=${product_version}" >> "$GITHUB_OUTPUT"
fi

echo "==> Downloading $tarball_url"
wget -q -O "$workdir/antigravity.tar.gz" "$tarball_url"

if [ -n "$sha256hash" ] && command -v sha256sum >/dev/null 2>&1; then
  echo "${sha256hash}  $workdir/antigravity.tar.gz" | sha256sum -c -
fi

echo "==> Preparing AppDir..."
mkdir -p "$workdir/AppDir/usr/bin"
tar -xzf "$workdir/antigravity.tar.gz" -C "$workdir/AppDir/usr/bin/" --strip-components=1

if extract_asar_icon "$workdir/AppDir/usr/bin/resources/app.asar" "$workdir/raw-icon.png"; then
  im_convert "$workdir/raw-icon.png" -resize 256x256 "$workdir/AppDir/${APP_ID}.png"
else
  im_convert -size 256x256 xc:royalblue \
    -fill white -gravity center -pointsize 48 -annotate 0 "AG" \
    "$workdir/AppDir/${APP_ID}.png"
fi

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
