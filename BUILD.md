# XHX — build & install guide

XHX is an iOS music app (SwiftUI UI + Kotlin Multiplatform core) that streams from
YouTube Music and mixes songs with an **AI Mix (beta)** DJ-style crossfade — a port of
the Dial/BitChord Android engine.

## What's in the box
- `shared/` — Kotlin Multiplatform core: AI Mix planner, policy, PCM analyzer, Swift facade.
- `iosApp/` — SwiftUI app: UI, InnerTube streaming client, audio analysis, dual-deck mixer.
- `.github/workflows/ios.yml` — builds an **unsigned** `.ipa` on a macOS runner.

## 1. Build the IPA (GitHub Actions)
The workflow runs on every push to `main`.
1. Open **Actions → iOS Build → latest run**.
2. Download the artifact **`XHX-unsigned-ipa`** (contains `XHX-unsigned.ipa`).

Build it locally on a Mac instead:
```bash
./gradlew :shared:compileKotlinJvm      # sanity: core compiles
cd iosApp && xcodegen generate
xcodebuild -project XHX.xcodeproj -target XHX -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  ENABLE_USER_SCRIPT_SANDBOXING=NO build
mkdir -p Payload && cp -R build/Build/Products/Release-iphoneos/XHX.app Payload/
zip -qr XHX-unsigned.ipa Payload
```

## 2. Install on iPhone with a free Apple ID
Use **Sideloadly** (easiest) or **AltStore / SideStore**:
1. Install [Sideloadly](https://sideloadly.io) on a Windows/macOS computer.
2. Connect the iPhone (trust the computer).
3. Drag `XHX-unsigned.ipa` in, sign in with your Apple ID.
4. Start — when it finishes, on the phone go
   **Settings → General → VPN & Device Management → Developer App → Trust**.
5. Free Apple ID apps **expire after 7 days**; re-run Sideloadly to re-sign.
   - On **iOS 14.0–16.6.1 / 17.0**, **TrollStore** installs permanently (no 7-day limit).

> No paid developer account is required. XHX targets **iOS 16.0+**.

## 3. Using AI Mix
- **AI Mix badge** (top-right of Home / Now Playing) toggles the engine.
- **ON** → songs blend at the outro: the shared Kotlin planner picks the transition,
  and the dual-deck mixer does an equal-power crossfade (beat-matched rate when the
  tempo is reachable). If the planner decides a pair is unmixable, it falls back to a
  plain crossfade instead of stopping.
- **OFF** → songs play fully, no mixing.
- Podcasts / live recordings are **never** auto-mixed.

## 4. Honest limitations
- **YouTube streaming** uses the unofficial InnerTube API (like the Android app). It can
  break when Google changes the signature/`n` parameters, and it is against YouTube ToS
  for distribution. Personal sideload only.
- The bundled ONNX models (`beat_this`, `vocals_umxhq`) are present in
  `iosApp/XHX/Resources/Models/`; the current build analyses PCM natively and keeps the
  models for the ONNX runtime integration. Without a model the app still beats/grids from
  the audio signal.
- Not yet pixel-identical to the Android UI; the design language (brand gradient
  `#FB5C74 → #FA233B`, dark theme, tabs, mini-player, now-playing) matches.
