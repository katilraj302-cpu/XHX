package com.xhx.shared.aimix

/**
 * AI Mix (beta) data model — ported 1:1 from the Dial/BitChord Android engine
 * (`com.music.bitchord.playback.smart.*`). Field names and semantics match the
 * original so the planner behaviour is identical.
 */

enum class TransitionStyle { EQUAL_POWER, GAPLESS, DJ_BLEND, DJ_FILTER }

enum class TransitionTier { BEATMATCHED, DJ_ASSISTED, PLAIN_CROSSFADE }

enum class FilterTransitionVariant { SWEEP, BASS_HANDOFF, ECHO_RIDE }

enum class CrossfadeMode { STANDARD, SMART }

data class EnergySample(val time: Double, val energy: Double)

data class MixCandidate(val time: Double, val score: Double, val type: String)

data class RankedMixCandidate(
    val time: Double,
    val score: Double,
    val type: String,
    val rankScore: Double,
    val discardedMusicSeconds: Double,
    val measured: Boolean,
)

data class BeatSide(val beats: List<Double>, val downbeats: List<Double>, val bpm: Double, val confidence: Double)

data class PairTraits(
    val tempoFar: Boolean,
    val keyClash: Boolean,
    val vocalConflict: Boolean,
    val phaseLockable: Boolean,
    val outgoingGrid: Boolean,
    val outgoingMeanEnergy: Double,
    val incomingMeanEnergy: Double,
) {
    companion object {
        fun of(out: TrackAnalysis, incoming: TrackAnalysis): PairTraits {
            val outBpm = orZero(out.bpm)
            val inBpm = orZero(incoming.bpm)
            val tempoFar = outBpm > 0.0 && inBpm > 0.0 && !stretchReachable(outBpm, inBpm)
            val k1 = trustedKey(out); val k2 = trustedKey(incoming)
            val keyClash = k1.isNotEmpty() && k2.isNotEmpty() && !harmonicallyCompatible(k1, k2)
            val vocalConflict = out.vocalProbability >= 0.62 && incoming.vocalProbability >= 0.62
            val phaseLockable = outBpm > 0.0 && inBpm > 0.0 && !tempoFar &&
                orZero(out.beatConfidence) >= 0.55 && orZero(incoming.beatConfidence) >= 0.55
            val outgoingGrid = outBpm > 0.0 && orZero(out.beatConfidence) >= 0.2
            return PairTraits(
                tempoFar = tempoFar,
                keyClash = keyClash,
                vocalConflict = vocalConflict,
                phaseLockable = phaseLockable,
                outgoingGrid = outgoingGrid,
                outgoingMeanEnergy = meanEnergy(out.energyCurve),
                incomingMeanEnergy = meanEnergy(incoming.energyCurve),
            )
        }
    }
}

data class TransitionPolicyVerdict(
    val tier: TransitionTier,
    val reasons: List<String>,
    val beatConfidence: Double,
)

/** Analysis of one track — beat grid + energy + vocal + mix candidates. */
data class TrackAnalysis(
    val status: String = "",
    val trackId: String = "",
    val duration: Double = 0.0,
    val bpm: Double = 0.0,
    val beatInterval: Double = 0.0,
    val beatConfidence: Double = 0.0,
    val downbeats: List<Double> = emptyList(),
    val phraseBoundaries: List<Double> = emptyList(),
    val firstBeat: Double = 0.0,
    val key: String = "",
    val keyConfidence: Double = 0.0,
    val audibleStartTime: Double? = null,
    val pickupTime: Double? = null,
    val introEndTime: Double = 0.0,
    val contentEndTime: Double = 0.0,
    val outroStartTime: Double = 0.0,
    val mixInTime: Double = 0.0,
    val mixOutTime: Double = 0.0,
    val mixInCandidates: List<MixCandidate> = emptyList(),
    val mixOutCandidates: List<MixCandidate> = emptyList(),
    val energyCurve: List<EnergySample> = emptyList(),
    val lowEnergyCurve: List<EnergySample> = emptyList(),
    val vocalActivityMask: List<Double> = emptyList(),
    val vocalProbability: Double = 0.0,
    val headBeats: BeatSide? = null,
    val tailBeats: BeatSide? = null,
    val vocalWindows: List<VocalWindow> = emptyList(),
    val levelWindows: List<LevelWindow> = emptyList(),
)

data class VocalWindow(val start: Double, val end: Double, val probability: Double)
data class LevelWindow(val start: Double, val end: Double, val rmsDb: Double)

data class Overlap(val overlap: Double, val transitionBeats: Int, val incomingPlaybackRate: Double)

/** The planner's decision for the boundary between outgoing and incoming tracks. */
data class TransitionPlan(
    val shouldStart: Boolean = false,
    val markerVisible: Boolean = true,
    val blocked: Boolean = false,
    val reason: String = "",
    val transitionStart: Double = 0.0,
    val transitionEnd: Double = 0.0,
    val fadeSeconds: Double = 0.0,
    val transitionStyle: TransitionStyle = TransitionStyle.EQUAL_POWER,
    val incomingCueTime: Double = 0.0,
    val incomingHandoffTime: Double = 0.0,
    val incomingPlaybackRate: Double = 1.0,
    val outgoingPlaybackRate: Double = 1.0,
    val handoffStartSeconds: Double = 0.0,
    val handoffDuration: Double = 0.0,
    val pickupSeconds: Double = 0.0,
    val transitionBeats: Int = 0,
    val bassSwap: Boolean = false,
    val handoffFraction: Double = 0.5,
    val bedPosition: Double = 0.5,
    val bassSwapFraction: Double = 0.7,
    val filterSweep: Double = 0.0,
    val filterVariant: FilterTransitionVariant = FilterTransitionVariant.SWEEP,
    val vocalOverlap: Double = 0.0,
    val outgoingBpm: Double = 0.0,
    val incomingBpm: Double = 0.0,
    val beatSeconds: Double = 0.0,
    val phaseLock: Boolean = false,
    val echoSeconds: Double = 0.0,
    val policyReasons: List<String> = emptyList(),
)
