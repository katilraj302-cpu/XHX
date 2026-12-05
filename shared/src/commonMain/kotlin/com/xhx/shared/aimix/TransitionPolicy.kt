package com.xhx.shared.aimix

import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

/**
 * Ported from `com.music.bitchord.playback.smart.TransitionPolicyKt`.
 * Pure functions: tier assessment, candidate ranking, tempo math.
 */

/** Weights added to a mix-in candidate's own score depending on its type. */
val MIX_IN_TYPE_WEIGHT: Map<String, Double> = mapOf(
    "main_drop" to 0.5,
    "intro_drop" to 0.4,
    "pickup" to 0.15,
    "phrase" to 0.1,
)

/** Score bonus for mix-out candidate types. */
val MIX_OUT_TYPE_SCORE: Map<String, Double> = mapOf(
    "energy_cliff" to 0.95,
    "interior_mix_out" to 0.95,
    "outro_start" to 0.9,
    "content_end" to 0.75,
)

fun orZero(d: Double): Double = if (d.isNaN()) 0.0 else d

fun clampD(d: Double, lo: Double, hi: Double): Double = if (d.isNaN()) lo else max(lo, min(hi, d))

/** Folds a tempo ratio into the same octave (within 0.67..1.5 of the outgoing tempo). */
fun alignTempoOctave(outgoing: Double, other: Double): Double {
    var o = other
    if (outgoing > 0.0 && other > 0.0) {
        while (o / outgoing > 1.5) o /= 2.0
        while (o / outgoing < 0.67) o *= 2.0
    }
    return o
}

/** True when the incoming tempo can be beat-matched to the outgoing one. */
fun stretchReachable(outgoing: Double, incoming: Double): Boolean {
    if (outgoing <= 0.0 || incoming <= 0.0) return false
    val ratio = outgoing / alignTempoOctave(outgoing, incoming)
    return ratio >= 0.899999999 && ratio <= 1.250000001
}

/** Classifies the pair as beatmatched, DJ-assisted or a plain crossfade. */
fun assessTransitionTier(out: TrackAnalysis, incoming: TrackAnalysis): TransitionPolicyVerdict {
    val outBpm = orZero(out.bpm)
    val inBpm = orZero(incoming.bpm)
    val outConf = orZero(out.beatConfidence)
    val inConf = orZero(incoming.beatConfidence)
    val minConf = min(outConf, inConf)
    val reasons = ArrayList<String>()

    if (outBpm < 40.0 || outBpm > 220.0) reasons.add("outgoing-tempo")
    if (inBpm < 40.0 || inBpm > 220.0) reasons.add("incoming-tempo")
    if (reasons.isNotEmpty()) return TransitionPolicyVerdict(TransitionTier.PLAIN_CROSSFADE, reasons, minConf)

    if (outConf < 0.2 && inConf < 0.2) {
        return TransitionPolicyVerdict(TransitionTier.PLAIN_CROSSFADE, listOf("beat-confidence"), minConf)
    }
    if (!stretchReachable(outBpm, inBpm)) reasons.add("tempo-distance")
    if (outConf < 0.55 || inConf < 0.55) reasons.add("beat-confidence")
    return TransitionPolicyVerdict(
        if (reasons.isEmpty()) TransitionTier.BEATMATCHED else TransitionTier.DJ_ASSISTED,
        reasons, minConf,
    )
}

/** Earliest credible start of audible content. */
fun audibleStartOf(t: TrackAnalysis): Double {
    val candidates = listOfNotNull(
        t.audibleStartTime?.takeIf { it >= 0.0 },
        t.pickupTime?.takeIf { it >= 0.0 },
        t.firstBeat.takeIf { it > 0.0 },
    )
    return candidates.minOrNull() ?: 0.0
}

/** Closest value to [d] within [window], or null. */
fun nearestValue(d: Double, window: Double, values: List<Double>): Double? {
    var best: Double? = null
    var bestDist = Double.MAX_VALUE
    for (v in values) {
        val dist = abs(v - d)
        if (dist <= window && dist < bestDist) { best = v; bestDist = dist }
    }
    return best
}

fun meanEnergy(curve: List<EnergySample>): Double {
    var sum = 0.0; var n = 0
    for (s in curve) {
        if (!s.energy.isNaN() && s.energy >= 0.0) { sum += s.energy; n++ }
    }
    return if (n > 0) sum / n else 0.0
}

/** Camelot-style pitch class index for each key name. */
val KEY_INDEX: Map<String, Int> = mapOf(
    "C" to 0, "C♯" to 1, "D♭" to 1, "D" to 2, "D♯" to 3, "E♭" to 3, "E" to 4,
    "F" to 5, "F♯" to 6, "G♭" to 6, "G" to 7, "G♯" to 8, "A♭" to 8, "A" to 9,
    "A♯" to 10, "B♭" to 10, "B" to 11,
)

/** The track's key, but only when the detector was reasonably confident. */
fun trustedKey(t: TrackAnalysis): String =
    if (t.key.isBlank() || t.keyConfidence < 0.25) "" else t.key

/** Splits a key like "A minor" into (pitch class index, mode). */
fun splitKey(key: String): Pair<Int?, String?> {
    val parts = key.trim().split(" ").take(6)
    val index = KEY_INDEX[parts.firstOrNull()]
    return index to parts.getOrNull(1)
}

/** True when two keys mix harmonically (adjacent on the Camelot wheel, or relative minor). */
fun harmonicallyCompatible(a: String, b: String): Boolean {
    val (na, ma) = splitKey(a)
    val (nb, mb) = splitKey(b)
    if (na == null || nb == null) return false
    val diff = min((na - nb + 12) % 12, (nb - na + 12) % 12)
    return if (ma == null || mb == null || ma == mb) diff <= 2 || diff == 5 else diff <= 1
}

/** Fraction of the planned overlap where both tracks are likely singing. */
fun plannedVocalOverlap(
    out: TrackAnalysis, incoming: TrackAnalysis,
    from: Double, to: Double, incomingOffset: Double, outRate: Double,
): Double {
    val span = to - from
    if (span > 0.0) {
        val f = simultaneousVocalFraction(out, incoming, from, to, incomingOffset, if (outRate <= 0.0) 1.0 else outRate)
        if (f != null) return f
    }
    return 0.0
}

/** Mean energy within [from, to) or null when the window is empty. */
fun averageEnergy(from: Double, to: Double, curve: List<EnergySample>): Double? {
    if (to <= from) return null
    var sum = 0.0; var n = 0
    for (s in curve) {
        if (s.time >= from && s.time < to && !s.energy.isNaN() && s.energy >= 0.0) { sum += s.energy; n++ }
    }
    return if (n > 0) sum / n else null
}

/** Mean vocal activity within [from, to] or null. */
fun vocalActivityBetween(t: TrackAnalysis, from: Double, to: Double): Double? {
    val mask = t.vocalActivityMask
    val curve = t.energyCurve
    if (mask.isEmpty() || mask.size != curve.size || to <= from) return null
    var sum = 0.0; var n = 0
    for (i in curve.indices) {
        val time = curve[i].time
        if (!time.isNaN() && time >= from && time <= to) {
            val v = mask[i]
            if (!v.isNaN()) { sum += v; n++ }
        }
    }
    return if (n > 0) sum / n else null
}

/** Effective content end: explicit [preferred], else track contentEnd, else [fallback], else duration. */
fun resolveContentEnd(t: TrackAnalysis, preferred: Double, fallback: Double): Double {
    if (orZero(preferred) != 0.0) return orZero(preferred)
    if (orZero(t.contentEndTime) != 0.0) return orZero(t.contentEndTime)
    if (orZero(fallback) != 0.0) return orZero(fallback)
    return orZero(t.duration)
}

/** Ranks mix-in points of the incoming track (best first). */
fun rankMixInCandidates(t: TrackAnalysis): List<RankedMixCandidate> {
    val candidates = t.mixInCandidates.filter { !it.time.isNaN() && it.time >= 0.0 }
    if (candidates.isEmpty()) return emptyList()
    val beat = orZero(t.beatInterval).takeIf { it > 0.0 }
        ?: if (orZero(t.bpm) > 0.0) 60.0 / t.bpm else 0.5
    val audible = audibleStartOf(t)
    val ranked = candidates.map { c ->
        var score = orZero(c.score) + (MIX_IN_TYPE_WEIGHT[c.type] ?: 0.0)
        if (nearestValue(c.time, beat / 2.0, t.downbeats) != null) score += 0.1
        if (c.time - audible < 4.0 * beat) score -= 0.2
        val vocal = vocalActivityBetween(t, max(audible, c.time - 16.0 * beat), c.time)
        if (vocal != null) score += (0.5 - vocal) * 0.4
        RankedMixCandidate(c.time, orZero(c.score), c.type, score, 0.0, true)
    }
    return ranked.sortedByDescending { it.rankScore }
}

/**
 * Ranks mix-out points of the outgoing track. Ports `rankMixOutCandidates`:
 * scores are boosted by type, discounted music seconds are estimated from the
 * energy curve, and candidates that would discard more than 12s are dropped.
 */
fun rankMixOutCandidates(t: TrackAnalysis, preferredEnd: Double, fallbackEnd: Double): List<RankedMixCandidate> {
    val contentEnd = resolveContentEnd(t, preferredEnd, fallbackEnd)
    if (contentEnd <= 0.0) return emptyList()

    val base = t.mixOutCandidates
        .filter { !it.time.isNaN() && it.time > 0.0 }
        .map { MixCandidate(it.time, orZero(it.score), it.type) }
        .toMutableList()

    if (base.isEmpty()) {
        val mixOut = orZero(t.mixOutTime)
        val outro = orZero(t.outroStartTime)
        if (mixOut > 0.0 && mixOut < contentEnd - 1.0) base.add(MixCandidate(mixOut, 0.95, "energy_cliff"))
        if (outro > 0.0 && outro < contentEnd - 1.0) base.add(MixCandidate(outro, 0.9, "outro_start"))
    }
    if (base.isEmpty()) base.add(MixCandidate(contentEnd, 0.75, "content_end"))
    if (base.none { abs(it.time - contentEnd) < 0.05 }) base.add(MixCandidate(contentEnd, 0.75, "content_end"))

    val ranked = base.map { c ->
        var score = c.score + (MIX_OUT_TYPE_SCORE[c.type] ?: 0.0)
        val discarded: Double
        val measured: Boolean
        val est = estimateDiscardedMusic(t, c.time, contentEnd)
        if (est != null) { discarded = est; measured = true }
        else { discarded = max(0.0, contentEnd - c.time); measured = false }
        if (c.type == "content_end") { /* content_end has its own weight; keep */ }
        RankedMixCandidate(c.time, c.score, c.type, score, discarded, measured)
    }
    val kept = ranked.filter { it.discardedMusicSeconds <= 12.0 }
    return kept.sortedWith(compareByDescending<RankedMixCandidate> { it.score }.thenBy { it.time })
}

/** Estimated seconds of music silenced after [from] until [contentEnd] (null if not measurable). */
private fun estimateDiscardedMusic(t: TrackAnalysis, from: Double, contentEnd: Double): Double? {
    val curve = t.energyCurve
    if (curve.size < 2 || contentEnd <= from) return null
    val positive = curve.map { it.energy }.filter { !it.isNaN() && it >= 0.0 }.sorted()
    if (positive.isEmpty()) return null
    val idx = ((positive.size - 1) * 0.85).toInt().coerceIn(0, positive.size - 1)
    val ref = orZero(positive[idx])
    if (ref <= 0.0) return null
    val floor = ref * 0.1
    val first = curve.first().time
    val last = curve.last().time
    if (first.isNaN() || last.isNaN() || last <= first) return null
    val step = (last - first) / (curve.size - 1)
    var acc = 0.0
    for (s in curve) {
        if (!s.time.isNaN() && s.time >= from && s.time <= contentEnd && s.energy >= floor) acc += step
    }
    return acc
}

/** Fraction of the overlapping window where both tracks have vocals (null if unmatchable). */
fun simultaneousVocalFraction(
    out: TrackAnalysis, incoming: TrackAnalysis,
    from: Double, to: Double, outScale: Double, incomingOffset: Double,
): Double? {
    val maskA = out.vocalActivityMask; val curveA = out.energyCurve
    val maskB = incoming.vocalActivityMask; val curveB = incoming.energyCurve
    if (maskA.isEmpty() || maskA.size != curveA.size) return null
    if (maskB.isEmpty() || maskB.size != curveB.size) return null
    if (to <= from) return null
    val scale = if (incomingOffset.isNaN() || incomingOffset <= 0.0) 1.0 else incomingOffset
    var considered = 0; var both = 0; var j = 0
    for (i in curveA.indices) {
        val time = curveA[i].time
        if (time.isNaN() || time < from) continue
        if (time > to) break
        considered++
        if (maskA[i] >= 0.25) {
            val mapped = (time - from) * scale + outScale
            while (j + 1 < curveB.size && curveB[j + 1].time <= mapped) j++
            if (j < maskB.size && maskB[j] >= 0.25) both++
        }
    }
    return if (considered > 0) both.toDouble() / considered else null
}
