package com.xhx.shared.aimix

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

/**
 * On-device analysis of decoded PCM — the portable fallback when the bundled
 * ONNX models (beat_this / vocals_umxhq) are not used, and the source of the
 * energy/level curves the planner needs either way.
 *
 * Produces the same [TrackAnalysis] shape the Android engine fills in:
 * beat grid, downbeats, phrase boundaries, energy + low-energy curves,
 * audible start, content/outro ends and mix-in/mix-out candidates.
 */
object PcmAnalyzer {

    const val WINDOW_SECONDS = 0.5      // energy window
    const val HOP_SECONDS = 0.25        // onset hop
    const val MIN_BPM = 60.0
    const val MAX_BPM = 200.0

    fun analyze(
        samples: FloatArray,
        sampleRate: Int,
        trackId: String = "",
    ): TrackAnalysis {
        if (samples.isEmpty() || sampleRate <= 0) return TrackAnalysis(status = "empty", trackId = trackId)
        val duration = samples.size.toDouble() / sampleRate

        // ---- energy + onset curves ---------------------------------------
        val energyCurve = rmsCurve(samples, sampleRate)
        val onset = onsetEnvelope(samples, sampleRate)
        val lowCurve = lowBandCurve(samples, sampleRate)

        // ---- tempo --------------------------------------------------------
        val tempo = estimateTempo(onset, sampleRate.toDouble())
        val bpm = tempo.bpm
        val beatInterval = if (bpm > 0.0) 60.0 / bpm else 0.0
        val beatConfidence = tempo.confidence

        // ---- beat grid ----------------------------------------------------
        val firstBeat = tempo.firstBeat
        val beats = ArrayList<Double>()
        if (beatInterval > 0.0) {
            var b = firstBeat
            var i = 0
            while (b < duration && i < 4096) { beats.add(b); b += beatInterval; i++ }
        }
        val downbeats = beats.filterIndexed { i, _ -> i % 4 == 0 }
        val phraseBoundaries = beats.filterIndexed { i, _ -> i % 16 == 0 }

        // ---- structure ----------------------------------------------------
        val audibleStart = firstAudible(energyCurve)
        val contentEnd = tailContentEnd(energyCurve, duration)
        val outroStart = max(0.0, contentEnd - 16.0)

        val mixIn = mixInCandidates(energyCurve, beats, audibleStart, beatInterval)
        val mixOut = mixOutCandidates(energyCurve, beats, contentEnd, beatInterval)

        val meanE = meanEnergy(energyCurve)
        val peakE = energyCurve.maxOfOrNull { it.energy } ?: 0.0

        return TrackAnalysis(
            status = "ready",
            trackId = trackId,
            duration = duration,
            bpm = bpm,
            beatInterval = beatInterval,
            beatConfidence = beatConfidence,
            downbeats = downbeats,
            phraseBoundaries = phraseBoundaries,
            firstBeat = firstBeat,
            key = "",
            keyConfidence = 0.0,
            audibleStartTime = if (audibleStart > 0.0) audibleStart else null,
            pickupTime = null,
            introEndTime = audibleStart,
            contentEndTime = contentEnd,
            outroStartTime = outroStart,
            mixInTime = mixIn.firstOrNull()?.time ?: 0.0,
            mixOutTime = mixOut.firstOrNull()?.time ?: 0.0,
            mixInCandidates = mixIn,
            mixOutCandidates = mixOut,
            energyCurve = energyCurve,
            lowEnergyCurve = lowCurve,
            vocalActivityMask = emptyList(),
            vocalProbability = 0.0,
            headBeats = BeatSide(beats = beats, downbeats = downbeats, bpm = bpm, confidence = beatConfidence),
            tailBeats = null,
            vocalWindows = emptyList(),
            levelWindows = levelWindows(energyCurve, meanE, peakE),
        )
    }

    private fun rmsCurve(samples: FloatArray, sampleRate: Int): List<EnergySample> {
        val win = max(1, (WINDOW_SECONDS * sampleRate).toInt())
        val hop = max(1, (WINDOW_SECONDS * sampleRate / 2).toInt())
        val out = ArrayList<EnergySample>()
        var i = 0
        var peak = 1e-9
        while (i + win <= samples.size) {
            var sum = 0.0
            for (j in i until i + win) { val s = samples[j]; sum += s * s }
            val rms = sqrt(sum / win)
            if (rms > peak) peak = rms
            out.add(EnergySample(i.toDouble() / sampleRate, rms))
            i += hop
        }
        // normalise to 0..1
        return out.map { EnergySample(it.time, (it.energy / peak).coerceIn(0.0, 1.0)) }
    }

    private fun lowBandCurve(samples: FloatArray, sampleRate: Int): List<EnergySample> {
        // Cheap low-band (bass) proxy: one-pole low-pass then RMS in windows.
        val alpha = (2.0 * PI * 200.0 / sampleRate).coerceIn(0.001, 0.999)
        val win = max(1, (WINDOW_SECONDS * sampleRate).toInt())
        val hop = max(1, win / 2)
        val out = ArrayList<EnergySample>()
        var y = 0.0
        var i = 0
        var peak = 1e-9
        val lp = FloatArray(samples.size)
        for (j in samples.indices) { y += alpha * (samples[j] - y); lp[j] = y.toFloat() }
        while (i + win <= lp.size) {
            var sum = 0.0
            for (j in i until i + win) { val s = lp[j]; sum += s * s }
            val rms = sqrt(sum / win)
            if (rms > peak) peak = rms
            out.add(EnergySample(i.toDouble() / sampleRate, rms))
            i += hop
        }
        return out.map { EnergySample(it.time, (it.energy / peak).coerceIn(0.0, 1.0)) }
    }

    private fun onsetEnvelope(samples: FloatArray, sampleRate: Int): DoubleArray {
        val hop = max(1, (HOP_SECONDS * sampleRate / 4).toInt())
        val win = hop * 2
        val n = if (samples.size > win) (samples.size - win) / hop + 1 else 0
        val env = DoubleArray(max(0, n))
        var prev = 0.0
        var i = 0
        var k = 0
        while (i + win <= samples.size && k < env.size) {
            var sum = 0.0
            for (j in i until i + win) { val s = samples[j]; sum += s * s }
            val e = sqrt(sum / win)
            val d = max(0.0, e - prev)
            env[k] = d
            prev = e
            i += hop
            k++
        }
        return env
    }

    private class Tempo(val bpm: Double, val confidence: Double, val firstBeat: Double)

    private fun estimateTempo(onset: DoubleArray, sampleRate: Double): Tempo {
        if (onset.size < 8) return Tempo(0.0, 0.0, 0.0)
        val hopSec = (HOP_SECONDS / 4.0)
        // Autocorrelation over plausible beat lags.
        val minLag = max(1, (60.0 / MAX_BPM / hopSec).toInt())
        val maxLag = max(2, (60.0 / MIN_BPM / hopSec).toInt()).coerceAtMost(onset.size - 1)
        if (maxLag <= minLag) return Tempo(0.0, 0.0, 0.0)

        var mean = 0.0
        for (v in onset) mean += v
        mean /= onset.size
        val x = DoubleArray(onset.size) { onset[it] - mean }

        var bestLag = 0
        var best = 0.0
        var total = 1e-9
        for (lag in minLag..maxLag) {
            var sum = 0.0
            var i = 0
            while (i + lag < x.size) { sum += x[i] * x[i + lag]; i++ }
            sum /= (x.size - lag)
            total += abs(sum)
            // prefer 90..180 bpm slightly
            if (sum > best) { best = sum; bestLag = lag }
        }
        if (bestLag == 0) return Tempo(0.0, 0.0, 0.0)
        var bpm = 60.0 / (bestLag * hopSec)
        while (bpm < 70.0) bpm *= 2.0
        while (bpm > 190.0) bpm /= 2.0
        val confidence = (best / (total / (maxLag - minLag + 1))).coerceIn(0.0, 1.0) / 4.0

        // beat phase: lag with max sum of onset at beats starting at offset
        val step = bestLag
        var bestOffset = 0
        var bestPhase = -1.0
        for (off in 0 until step.coerceAtLeast(1)) {
            var sum = 0.0
            var i = off
            while (i < onset.size) { sum += onset[i]; i += step }
            if (sum > bestPhase) { bestPhase = sum; bestOffset = off }
        }
        val firstBeat = bestOffset * hopSec
        return Tempo(bpm, confidence, firstBeat)
    }

    private fun firstAudible(curve: List<EnergySample>): Double {
        if (curve.isEmpty()) return 0.0
        val thr = (curve.maxOfOrNull { it.energy } ?: 0.0) * 0.12
        for (s in curve) if (s.energy >= thr) return s.time
        return 0.0
    }

    private fun tailContentEnd(curve: List<EnergySample>, duration: Double): Double {
        if (curve.isEmpty()) return duration
        val peak = curve.maxOfOrNull { it.energy } ?: return duration
        val floor = peak * 0.08
        var end = duration
        var i = curve.size - 1
        while (i >= 0 && curve[i].energy < floor) { end = curve[i].time; i-- }
        return if (end <= 0.0) duration else end
    }

    private fun mixInCandidates(
        curve: List<EnergySample>, beats: List<Double>, audibleStart: Double, beatInterval: Double,
    ): List<MixCandidate> {
        if (curve.size < 3) return emptyList()
        val out = ArrayList<MixCandidate>()
        for (i in 1 until curve.size - 1) {
            val rise = curve[i + 1].energy - curve[i - 1].energy
            val local = curve[i].energy
            if (rise > 0.10 && local > 0.15) {
                var t = curve[i].time
                if (beats.isNotEmpty() && beatInterval > 0.0) {
                    t = beats.minByOrNull { abs(it - t) } ?: t
                }
                val type = if (local > 0.6) "main_drop" else if (t - audibleStart < 8.0) "intro_drop" else "pickup"
                out.add(MixCandidate(t, local.coerceIn(0.0, 1.0), type))
            }
        }
        return out
            .sortedByDescending { it.score + (MIX_IN_TYPE_WEIGHT[it.type] ?: 0.0) }
            .distinctBy { (it.time * 4).toInt() }
            .take(12)
    }

    private fun mixOutCandidates(
        curve: List<EnergySample>, beats: List<Double>, contentEnd: Double, beatInterval: Double,
    ): List<MixCandidate> {
        if (curve.size < 3) return emptyList()
        val out = ArrayList<MixCandidate>()
        for (i in 1 until curve.size - 1) {
            val drop = curve[i + 1].energy - curve[i - 1].energy
            val local = curve[i].energy
            if (drop < -0.12 && local > 0.15 && curve[i].time > contentEnd - 45.0) {
                var t = curve[i].time
                if (beats.isNotEmpty() && beatInterval > 0.0) t = beats.minByOrNull { abs(it - t) } ?: t
                out.add(MixCandidate(t, local.coerceIn(0.0, 1.0), "energy_cliff"))
            }
        }
        if (out.isEmpty()) return emptyList()
        return out.sortedByDescending { it.score }.distinctBy { (it.time * 4).toInt() }.take(12)
    }

    private fun levelWindows(curve: List<EnergySample>, mean: Double, peak: Double): List<LevelWindow> {
        if (curve.isEmpty()) return emptyList()
        return curve.map { LevelWindow(it.time, it.time + WINDOW_SECONDS, 20.0 * kotlin.math.log10(it.energy.coerceAtLeast(1e-6))) }
    }

    private fun meanEnergy(curve: List<EnergySample>): Double =
        if (curve.isEmpty()) 0.0 else curve.sumOf { it.energy } / curve.size
}
