<h2 align="center">Antigravity AppImages</h2>
<p align="center">Unofficial community-built AppImages for <strong>Antigravity</strong> and <strong>Antigravity IDE</strong>.</p>

## Downloads

- **Antigravity**: nightly AppImage builds published as `nightly-YYYY.MM.DD` releases (`AntiGravity-x86_64.AppImage`).
- **Antigravity-IDE**: versioned AppImage builds published as version-tagged releases (`Antigravity-IDE-x86_64.AppImage`).

See the [Releases](../../releases) page for both.

## Running

```bash
chmod +x AntiGravity-x86_64.AppImage
./AntiGravity-x86_64.AppImage
```

```bash
chmod +x Antigravity-IDE-x86_64.AppImage
./Antigravity-IDE-x86_64.AppImage
```

You can also double-click the AppImage in your file manager, or use [AppImageLauncher](https://github.com/TheAssassin/AppImageLauncher) for desktop integration.

## What gets built

- `.github/workflows/anti-gravity.yml` — builds the **Antigravity** AppImage from the latest stable Linux release feed.
- `.github/workflows/release.yml` — builds the **Antigravity-IDE** AppImage from the latest IDE release metadata.

Both workflows run on a schedule and can also be triggered manually via `workflow_dispatch`.

## Build locally

```bash
./.github/script/antigravity.sh      # builds AntiGravity-x86_64.AppImage
./.github/script/antigravity-ide.sh  # builds Antigravity-IDE-x86_64.AppImage
```

Dependencies: `curl`, `jq`, `wget`, ImageMagick (`convert`), and `zsync`. `linuxdeploy` is downloaded automatically if not present.
