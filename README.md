# XHX (iOS)

iOS version of the **Dial** music app (Metrolist / BitChord lineage) — same UI, same
features, same **AI Mix (beta)** engine, YouTube Music source.

- **Shared core:** Kotlin Multiplatform (`shared/`) — AI Mix planner, analysis models, API.
- **UI:** SwiftUI (`iosApp/`).
- **Build:** GitHub Actions macOS runner → unsigned `.ipa` artifact.
- **Install:** sign the unsigned IPA with a free Apple ID via Sideloadly / AltStore.

## Build locally (needs macOS + Xcode)
```bash
./gradlew :shared:assemble
cd iosApp && xcodegen generate && open XHX.xcodeproj
```

## Cloud build
Push to `main` → Actions → *iOS Build* → download `XHX-unsigned-ipa`.
