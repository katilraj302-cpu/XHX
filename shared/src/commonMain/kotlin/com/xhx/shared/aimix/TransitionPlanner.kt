package com.xhx.shared.aimix

import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * The AI Mix transition planner — a strategy-faithful port of
 * `com.music.bitchord.playback.smart.TransitionPlannerKt#mixPlan`.
 *
 * The Android original is ~3.4k lines of Kotlin compiled to obfuscated bytecode.
 * This port reproduces the observable decision policy:
 *
 *  1. Guard rails: unknown duration, too-short tracks and spoken/live content are blocked.
 *  2. Tier: BEATMATCHED / DJ_ASSISTED / PLAIN_CROSSFADE (see [assessTransitionTier]).
 *  3. PLAIN_CROSSFADE -> EQUAL_POWER fade of `crossfadeSeconds`.
 *  4. DJ tiers -> beat-matched overlap. `transitionBeats` comes from the tier +
 *     key/vocal conflict, blend length is `beats * 60/bpm` folded to whole bars and
 *     clamped (4..6s low, 12..16s high). Incoming cue is the best-ranked mix-in
 *     point; the outgoing start is snapped to a phrase boundary.
 *  5. Filter variant is BASS_HANDOFF when the outgoing is loud and the incoming
 *     starts quiet, otherwise SWEEP.
 */

/** Thresholds used by the planner (kept explicit so behaviour is auditable). */
object MixConstants {
    const val MIN_SONGS_SECONDS = 45.0      // songs shorter than this never mix
    const val HEAD_ANALYSIS_SECONDS = 29.76 // analysis head window
    const val MAX_CANDIDATE_DISCARD = 12.0
    const val LOW_BPM_MIN_BLEND = 4.0
    const val LOW_BPM_MAX_BLEND = 12.0
    const val HIGH_BPM_MIN_BLEND = 6.0
    const val HIGH_BPM_MAX_BLEND = 16.0
    const val HIGH_BPM_THRESHOLD = 140.0
}

private val LIVE_TEXT = Regex(
    "[(\\[]\\s*(?:[^)\\]]*\\s)?live(?:\\s+(?:at|from|in|on|version|session|recording|performance|edit)\\b[^)\\]]*)?\\s*[)\\]]" +
        "|[-–—]\\s*live(?:\\s+(?:at|from|in|on|version|session|recording|performance|edit)\\b.*)?\\s*$" +
        "|^\\s*live\\s*(?::|\\s(?:at|from|in|on)\\b)",
    RegexOption.IGNORE_CASE,
)
private val SPOKEN_TEXT = Regex("\\b(podcast|episode|audiobook|concert)\\b", RegexOption.IGNORE_CASE)

/** True when the title looks like a live recording or an episode/podcast. */
fun isSpokenOrLive(title: String): Boolean =
    SPOKEN_TEXT.containsMatchIn(title) || LIVE_TEXT.containsMatchIn(title)

fun latestIncomingCue(d: Double): Double =
    if (d.isNaN() || d <= 0.0) Double.POSITIVE_INFINITY else d * 0.25

private fun normalizedTempoRatio(out: Double, incoming: Double): Double {
    if (out <= 0.0 || incoming <= 0.0) return 1.0
    var d2 = incoming / out
    while (d2 > 1.5) d2 /= 2.0
    while (d2 < 0.67) d2 *= 2.0
    return d2
}

fun roundRate(d: Double): Double = (d * 10000).roundToInt() / 10000.0

/** Snaps [seconds] to a whole number of 4-beat bars, capped at [maxSeconds]. */
fun wholeBars(seconds: Double, beatSeconds: Double, maxSeconds: Double): Double {
    if (beatSeconds <= 0.0) return seconds
    val bar = 4.0 * beatSeconds
    var bars = kotlin.math.round(seconds / bar)
    if (bars * bar > maxSeconds + 1e-6) bars = kotlin.math.floor(maxSeconds / bar + 1e-6)
    return if (bars >= 1.0) bars * bar else seconds
}

/** Earliest audible start of the incoming track. */
fun incomingStartPoint(t: TrackAnalysis): Double {
    val c = listOfNotNull(
        t.audibleStartTime?.takeIf { it >= 0.0 },
        t.pickupTime?.takeIf { it >= 0.0 },
        t.firstBeat.takeIf { it >= 0.0 },
    )
    return c.firstOrNull() ?: 0.0
}

private fun timedValueNearOrBefore(values: List<Double>, d: Double, window: Double, floor: Double): Double? {
    var best: Double? = null
    for (v in values) {
        if (!v.isNaN() && abs(v - d) <= window && v >= floor) {
            if (best == null || abs(v - d) < abs(best - d)) best = v
        }
    }
    return best ?: nearestAtOrBefore(values, d)
}

private fun nearestAtOrBefore(values: List<Double>, d: Double): Double? {
    var best: Double? = null
    for (v in values) {
        if (!v.isNaN() && v <= d) { if (best == null || v > best) best = v }
    }
    return best
}

/** Snaps the transition start to a phrase boundary (or downbeat) near [d]. */
fun alignedTransitionStart(
    t: TrackAnalysis, d: Double, dFloor: Double, atOrBefore: Boolean, latest: Double,
): Double {
    val beat = orZero(t.beatInterval).takeIf { it > 0.0 }
        ?: if (orZero(t.bpm) > 0.0) 60.0 / t.bpm else 0.0
    val phraseWindow = max(1.0, 4.0 * beat)
    val downbeatWindow = max(0.75, 2.0 * beat)
    val candidate = if (atOrBefore) {
        timedValueNearOrBefore(t.phraseBoundaries, d, phraseWindow, latest)
            ?: timedValueNearOrBefore(t.downbeats, d, downbeatWindow, latest)
    } else {
        nearestValue(d, phraseWindow, t.phraseBoundaries)
            ?: nearestValue(d, downbeatWindow, t.downbeats)
    }
    val start = candidate ?: d
    return clampD(start, latest, dFloor)
}

/** Picks BASS_HANDOFF when the outgoing is loud and the incoming starts quiet. */
fun filterVariantFor(out: TrackAnalysis, incoming: TrackAnalysis, boundary: Double, beat: Double): FilterTransitionVariant {
    if (beat <= 0.0) return FilterTransitionVariant.SWEEP
    val window = 8.0 * beat
    val refOut = refEnergy(out.lowEnergyCurve) ?: return FilterTransitionVariant.SWEEP
    val refIn = refEnergy(incoming.lowEnergyCurve) ?: return FilterTransitionVariant.SWEEP
    val startIn = incomingStartPoint(incoming)
    val outAvg = averageEnergy(boundary - window, boundary, out.lowEnergyCurve)
    val inAvg = averageEnergy(startIn, startIn + window, incoming.lowEnergyCurve)
    return if (outAvg != null && inAvg != null &&
        outAvg / refOut >= 0.5 && inAvg / refIn >= 0.5
    ) FilterTransitionVariant.SWEEP else FilterTransitionVariant.BASS_HANDOFF
}

private fun refEnergy(curve: List<EnergySample>): Double? {
    if (curve.isEmpty()) return null
    val positive = curve.map { it.energy }.filter { !it.isNaN() && it >= 0.0 }.sorted()
    if (positive.isEmpty()) return null
    return orZero(positive[(positive.size - 1).coerceAtLeast(0)])
}

private fun energyFactor(out: TrackAnalysis, incoming: TrackAnalysis, boundary: Double, beat: Double): Double {
    if (beat <= 0.0) return 1.0
    val window = 8.0 * beat
    val outRef = meanEnergy(out.energyCurve)
    val inRef = meanEnergy(incoming.energyCurve)
    if (outRef <= 0.0 || inRef <= 0.0) return 1.0
    val startIn = incomingStartPoint(incoming)
    val o = averageEnergy(boundary - window, boundary, out.energyCurve)
    val i = averageEnergy(startIn, startIn + window, incoming.energyCurve)
    if (o != null && i != null && o / outRef < 0.7 && i / inRef < 0.7) return 2.0
    return 1.0
}

/**
 * Plans the transition between two analysed tracks.
 *
 * @param out analysed outgoing track
 * @param incoming analysed incoming track
 * @param boundary outgoing-track time (seconds) where the mix should land
 * @param reason planner reason tag (e.g. "content_end", "energy_cliff")
 * @param incomingStartHint desired incoming start time hint (0 = auto)
 * @param crossfadeSeconds user's crossfade setting (used by PLAIN_CROSSFADE)
 * @param pairTraits optional precomputed traits (computed when null)
 * @param title outgoing track title, used for the spoken/live guard
 */
fun mixPlan(
    out: TrackAnalysis,
    incoming: TrackAnalysis,
    boundary: Double,
    reason: String = "",
    incomingStartHint: Double = 0.0,
    crossfadeSeconds: Double = 0.0,
    pairTraits: PairTraits? = null,
    title: String = "",
): TransitionPlan {
    // --- guard rails -------------------------------------------------------
    if (out.duration <= 0.0 || incoming.duration <= 0.0) return blocked(0.0, 0.0, "no-duration")
    if (out.duration < MixConstants.MIN_SONGS_SECONDS || incoming.duration < MixConstants.MIN_SONGS_SECONDS) {
        return blocked(boundary, boundary, "short-duration-guard")
    }
    if (title.isNotEmpty() && isSpokenOrLive(title)) return blocked(0.0, 0.0, "blocked-speech-or-live")

    val traits = pairTraits ?: PairTraits.of(out, incoming)
    val tier = assessTransitionTier(out, incoming)
    val outBpm = orZero(out.bpm)
    val inBpm = orZero(incoming.bpm)
    val beat = if (orZero(out.beatInterval) > 0.0) orZero(out.beatInterval)
        else if (outBpm > 0.0) 60.0 / outBpm else 0.5

    // --- plain crossfade ---------------------------------------------------
    if (tier.tier == TransitionTier.PLAIN_CROSSFADE) {
        val mixOut = rankMixOutCandidates(out, 0.0, boundary).firstOrNull()?.time ?: boundary
        val fade = clampD(if (crossfadeSeconds > 0.0) crossfadeSeconds else 8.0, 2.0, 12.0)
        val start = max(0.0, mixOut - fade)
        return TransitionPlan(
            shouldStart = true, blocked = false, reason = "smart-plain-crossfade",
            transitionStart = start, transitionEnd = mixOut, fadeSeconds = fade,
            transitionStyle = TransitionStyle.EQUAL_POWER,
            incomingCueTime = incomingStartPoint(incoming),
            outgoingBpm = outBpm, incomingBpm = inBpm, beatSeconds = beat,
            policyReasons = tier.reasons,
        )
    }

    // --- DJ mix ------------------------------------------------------------
    val tempoRatio = normalizedTempoRatio(outBpm, inBpm)
    val incomingRate = if (traits.tempoFar) 1.0 else roundRate(1.0 / tempoRatio)

    // transitionBeats: tier + conflicts, then the energy-aware length factor.
    val factor = energyFactor(out, incoming, boundary, beat)
    val i4 = when {
        traits.tempoFar -> 12
        (traits.keyClash || traits.vocalConflict) -> 8
        else -> 16
    }
    val transitionBeats = ((i4 * factor).roundToInt()).coerceIn(4, 32)

    val minBlend = if (outBpm >= MixConstants.HIGH_BPM_THRESHOLD) MixConstants.HIGH_BPM_MIN_BLEND else MixConstants.LOW_BPM_MIN_BLEND
    val maxBlend = if (factor <= 1.0) MixConstants.LOW_BPM_MAX_BLEND else MixConstants.HIGH_BPM_MAX_BLEND
    var blend = clampD(transitionBeats * beat, minBlend, maxBlend)
    blend = wholeBars(blend, beat, maxBlend)

    // Incoming cue: best mix-in candidate within the allowed window.
    val latestCue = latestIncomingCue(incoming.duration)
    val cue = rankMixInCandidates(incoming)
        .firstOrNull { it.time <= latestCue }?.time
        ?: incomingStartPoint(incoming)

    // Outgoing transition start: snapped to a phrase boundary before the boundary.
    val rawStart = max(0.0, boundary - blend)
    val transitionStart = alignedTransitionStart(out, rawStart, max(0.0, boundary - blend), false, max(0.0, boundary - maxBlend))
    val transitionEnd = boundary

    val filterVariant = filterVariantFor(out, incoming, boundary, beat)
    val style = if (traits.phaseLockable) TransitionStyle.DJ_BLEND else TransitionStyle.DJ_FILTER

    return TransitionPlan(
        shouldStart = true,
        blocked = false,
        reason = if (tier.tier == TransitionTier.BEATMATCHED) "smart-beatmatched" else "smart-duration",
        transitionStart = transitionStart,
        transitionEnd = transitionEnd,
        fadeSeconds = transitionEnd - transitionStart,
        transitionStyle = style,
        incomingCueTime = cue,
        incomingHandoffTime = cue,
        incomingPlaybackRate = incomingRate,
        outgoingPlaybackRate = 1.0,
        handoffStartSeconds = transitionEnd - transitionStart,
        handoffDuration = transitionEnd - transitionStart,
        pickupSeconds = incomingStartPoint(incoming),
        transitionBeats = transitionBeats,
        bassSwap = filterVariant == FilterTransitionVariant.BASS_HANDOFF,
        handoffFraction = 0.5,
        bedPosition = 0.5,
        bassSwapFraction = 0.7,
        filterSweep = if (filterVariant == FilterTransitionVariant.SWEEP) 1.0 else 0.0,
        filterVariant = filterVariant,
        outgoingBpm = outBpm,
        incomingBpm = inBpm,
        beatSeconds = beat,
        phaseLock = traits.phaseLockable,
        policyReasons = tier.reasons,
    )
}

fun blocked(from: Double, to: Double, reason: String): TransitionPlan =
    TransitionPlan(shouldStart = false, blocked = true, reason = reason, transitionStart = from, transitionEnd = to)
