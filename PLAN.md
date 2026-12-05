# XHX — build plan

## Locked spec
- Approach: Kotlin Multiplatform (core) + SwiftUI (UI)
- Name: XHX  |  Bundle: com.xhx.app  |  iOS 16+
- Source: YouTube Music (Innertube) — same as Dial
- Install: free Apple ID sideload (7-day re-sign)
- Scope: full parity incl. AI Mix (beta)

## Phases
0. [x] Repo + KMP skeleton + GitHub Actions macOS build  (this)
1. [ ] UI shell: navigation, library, home, mini-player, now-playing
2. [ ] Streaming (Innertube Swift/KMP) + AVFoundation playback
3. [ ] AI Mix: port ONNX models (ONNX Runtime iOS) + shared planner + crossfade
4. [ ] Feature parity: lyrics, downloads, playlists, search, settings, 20 languages
5. [ ] Polish + sign + sideload + test on device
