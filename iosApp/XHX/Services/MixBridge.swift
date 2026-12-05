import Foundation
import UIKit
import Shared

/// Bridge to the shared Kotlin AI Mix planner (`MixFacadeKt.planMixSimple`).
/// All inputs/outputs are primitives so the Kotlin/Native export stays stable.
enum MixBridge {

    struct Decision {
        let shouldStart: Bool
        let blocked: Bool
        let reason: String
        let style: String
        let fadeSeconds: Double
        let transitionBeats: Int
        let incomingCueTime: Double
        let incomingPlaybackRate: Double
        let bassSwap: Bool
        let filterSweep: Bool
        let filterVariant: String
        let phaseLock: Bool
        let tier: String
    }

    static func plan(out: TrackAnalysisLite, incoming: TrackAnalysisLite,
                     boundary: Double, crossfadeSeconds: Double, title: String) -> Decision {
        let d = MixFacadeKt.planMixSimple(
            outBpm: out.bpm,
            outBeatConfidence: out.beatConfidence,
            outDuration: out.duration,
            outBeatInterval: out.beatInterval,
            inBpm: incoming.bpm,
            inBeatConfidence: incoming.beatConfidence,
            inDuration: incoming.duration,
            boundary: boundary,
            crossfadeSeconds: crossfadeSeconds,
            title: title
        )
        return Decision(
            shouldStart: d.shouldStart,
            blocked: d.blocked,
            reason: d.reason,
            style: d.style,
            fadeSeconds: d.fadeSeconds,
            transitionBeats: Int(d.transitionBeats),
            incomingCueTime: d.incomingCueTime,
            incomingPlaybackRate: d.incomingPlaybackRate,
            bassSwap: d.bassSwap,
            filterSweep: d.filterSweep,
            filterVariant: d.filterVariant,
            phaseLock: d.phaseLock,
            tier: d.tier
        )
    }

    static var version: String { PlatformKt.xhxVersion() }
    /// Read straight from UIKit: the Kotlin `expect`/`actual` platform string
    /// exports under the file name (`Platform_iosKt`), not `PlatformKt`, so we
    /// keep this on the Swift side for a stable symbol.
    static var platform: String {
        "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
    }
}
