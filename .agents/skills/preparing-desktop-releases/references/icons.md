# Icons from one 1024 master

Start from **one full-bleed square master** (no rounded corners, no transparent margin) with the mark in the middle ~61%. A desktop icon may wrap it in a rounded plate; mobile must use the full-bleed master.

## Generate

- In an Oroma document: the master frame/component plus `store_assets_export` writes `desktop/app.ico` (16–256), `app.icns`, `icon.png` 1024, hicolor PNGs, and per-store listing art.
- Otherwise: `sips` + `iconutil -c icns` for `.icns`; an ICO encoder for `.ico` (16, 24, 32, 48, 64, 128, 256).

## Wire per target

| Target | Where |
|---|---|
| Parcel (`.parcel` + store `.parcel`) | `GeneralSettings.Icon` (1024 PNG), `Win32Settings.InstallerIcon` (`.ico`; Parcel generates the MSIX visual assets from it), `MacOsSettings.AppIcon` (`.icns`), `LinuxSettings.AppIcon` (PNG) |
| Windows `.exe` | csproj `<ApplicationIcon>Assets\AppIcon\app.ico</ApplicationIcon>` |
| Window / taskbar (Win, Linux) | Avalonia `Window.Icon` (`avares://<Assembly>/Assets/AppIcon/icon-256.png`, `<AvaloniaResource Include=…>`). Code-built windows: decode once into a cached `WindowIcon`. A class with an `Icon(...)` method hides the property — use `SetValue(IconProperty, …)`. macOS uses the bundle `.icns`. |
| Velopack installers | `vpk pack --icon` (`.ico` win, `.icns` mac, PNG linux) |
| iOS | `Assets.xcassets/AppIcon.appiconset` with one **opaque** (RGB, no alpha) 1024 `universal`/`ios` image + `Contents.json`; Info.plist `XSAppIconAssets = Assets.xcassets/AppIcon.appiconset`. iOS applies its own mask. |
| Android (minSdk 26) | Adaptive icon: `mipmap-{m,h,xh,xxh,xxxh}dpi/ic_launcher_foreground.png` at 108/162/216/324/432 px (mark only, transparent, inside the 66/108 dp safe zone — the master's middle 61% fits); `drawable/ic_launcher_background.xml` (solid or the master's gradient as a `<shape><gradient>`); `mipmap-anydpi-v26/ic_launcher.xml` + `ic_launcher_round.xml`; manifest `android:icon="@mipmap/ic_launcher" android:roundIcon="@mipmap/ic_launcher_round"`. |

Render the Android foreground from the design (same mark instance, transparent frame) rather than cropping a bitmap.

## Verify

- MSIX: `unzip -p out.msix 'Assets/Square150x150Logo.png' > t.png` and look at it.
- iOS (even when the full iOS build is blocked by an Xcode/workload mismatch): `xcrun actool Assets.xcassets --compile out --platform iphoneos --minimum-deployment-target 17.0 --app-icon AppIcon --output-partial-info-plist p.plist` → `Assets.car` + `CFBundleIconName AppIcon`.
- Android: build, then `unzip -l app-Signed.apk | grep ic_launcher` and grep the merged manifest in `obj/` for `android:icon`.
- App still starts: run the tests that construct the main window (a missing `avares` icon throws at window creation).
