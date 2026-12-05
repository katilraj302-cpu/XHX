package com.xhx.shared.aimix

/**
 * Swift-facing facade. Uses only primitive parameters/returns so the Kotlin/Native
 * Objective-C export is predictable (no arrays, no defaulted constructors).
 *
 * iOS computes the raw numbers (tempo, confidence, durations, cue point) from its
 * own PCM analysis and calls [planMixSimple]; the decision policy itself lives
 * here, shared with Android.
 */
data class MixDecision(
    val shouldStart: Boolean,
    val blocked: Boolean,
    val reason: String,
    val style: String,
    val fadeSeconds: Double,
    val transitionBeats: Int,
    val incomingCueTime: Double,
    val incomingPlaybackRate: Double,
    val bassSwap: Boolean,
    val filterSweep: Boolean,
    val filterVariant: String,
    val phaseLock: Boolean,
    val tier: String,
)

/**
 * Plans the transition between two tracks from scalar analysis inputs.
 *
 * @param outBpm / inBpm detected tempo
 * @param outBeatConfidence / inBeatConfidence 0..1 beat-grid confidence
 * @param outDuration / inDuration track length in seconds
 * @param outBeatInterval seconds per beat of the outgoing track (0 if unknown)
 * @param boundary outgoing-track time (s) where the mix should land
 * @param crossfadeSeconds user's manual crossfade setting (0 = AI chooses)
 * @param title outgoing title, used for the spoken/live guard
 */
fun planMixSimple(
    outBpm: Double,
    outBeatConfidence: Double,
    outDuration: Double,
    outBeatInterval: Double,
    inBpm: Double,
    inBeatConfidence: Double,
    inDuration: Double,
    boundary: Double,
    crossfadeSeconds: Double,
    title: String,
): MixDecision {
    val out = TrackAnalysis(
        status = "ready", duration = outDuration, bpm = outBpm,
        beatInterval = outBeatInterval, beatConfidence = outBeatConfidence,
    )
    val incoming = TrackAnalysis(
        status = "ready", duration = inDuration, bpm = inBpm, beatConfidence = inBeatConfidence,
    )
    val plan = mixPlan(
        out = out, incoming = incoming, boundary = boundary,
        crossfadeSeconds = crossfadeSeconds, title = title,
    )
    return MixDecision(
        shouldStart = plan.shouldStart,
        blocked = plan.blocked,
        reason = plan.reason,
        style = plan.transitionStyle.name,
        fadeSeconds = plan.fadeSeconds,
        transitionBeats = plan.transitionBeats,
        incomingCueTime = plan.incomingCueTime,
        incomingPlaybackRate = plan.incomingPlaybackRate,
        bassSwap = plan.bassSwap,
        filterSweep = plan.filterVariant == FilterTransitionVariant.SWEEP,
        filterVariant = plan.filterVariant.name,
        phaseLock = plan.phaseLock,
        tier = assessTransitionTier(out, incoming).tier.name,
    )
}

/** True when a title should never be auto-mixed (podcast/episode/live). */
fun isSpokenOrLiveTitle(title: String): Boolean = isSpokenOrLive(title)
