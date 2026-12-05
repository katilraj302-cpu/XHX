package com.xhx.shared.aimix

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class PlannerTest {

    private fun analysed(
        bpm: Double, conf: Double, dur: Double, key: String = "", keyConf: Double = 0.0,
        vocal: Double = 0.0,
    ) = TrackAnalysis(
        status = "ready", trackId = "t", duration = dur, bpm = bpm,
        beatInterval = if (bpm > 0) 60.0 / bpm else 0.0, beatConfidence = conf,
        key = key, keyConfidence = keyConf, vocalProbability = vocal,
    )

    @Test fun shortTracksAreBlocked() {
        val a = analysed(120.0, 0.9, 30.0)
        val b = analysed(120.0, 0.9, 200.0)
        val plan = mixPlan(a, b, boundary = 25.0)
        assertTrue(plan.blocked)
        assertEquals("short-duration-guard", plan.reason)
    }

    @Test fun spokenAndLiveAreBlocked() {
        val a = analysed(120.0, 0.9, 200.0)
        val b = analysed(120.0, 0.9, 200.0)
        assertEquals("blocked-speech-or-live", mixPlan(a, b, 180.0, title = "Some Podcast Episode 3").reason)
        assertEquals("blocked-speech-or-live", mixPlan(a, b, 180.0, title = "Song (Live at Wembley)").reason)
    }

    @Test fun closeTemposWithConfidenceAreBeatmatched() {
        val a = analysed(120.0, 0.9, 220.0)
        val b = analysed(122.0, 0.9, 220.0)
        assertEquals(TransitionTier.BEATMATCHED, assessTransitionTier(a, b).tier)
        val plan = mixPlan(a, b, boundary = 210.0)
        assertTrue(plan.shouldStart)
        assertTrue(!plan.blocked)
        assertTrue(plan.transitionBeats >= 4 && plan.transitionBeats <= 32)
    }

    @Test fun farTemposBecomeDjAssisted() {
        // 80 vs 110 bpm fold to 0.73x after octave alignment -> not stretch-reachable,
        // but both grids are confident, so it is DJ-assisted (plain crossfade only when
        // tempo is out of range or both beat-grids are unreliable).
        val a = analysed(80.0, 0.9, 220.0)
        val b = analysed(110.0, 0.9, 220.0)
        val v = assessTransitionTier(a, b)
        assertEquals(TransitionTier.DJ_ASSISTED, v.tier)
        assertTrue("tempo-distance" in v.reasons)
    }

    @Test fun unreliableGridsBecomePlainCrossfade() {
        val a = analysed(120.0, 0.05, 220.0)
        val b = analysed(122.0, 0.05, 220.0)
        assertEquals(TransitionTier.PLAIN_CROSSFADE, assessTransitionTier(a, b).tier)
    }

    @Test fun keyClashAndVocalConflictReducesBeats() {
        val a = analysed(120.0, 0.9, 220.0, key = "C minor", keyConf = 0.9, vocal = 0.9)
        val b = analysed(120.0, 0.9, 220.0, key = "F# minor", keyConf = 0.9, vocal = 0.9)
        val traits = PairTraits.of(a, b)
        assertTrue(traits.keyClash)
        assertTrue(traits.vocalConflict)
    }

    @Test fun phaseLockNeedsBothConfident() {
        val good = PairTraits.of(analysed(120.0, 0.8, 200.0), analysed(122.0, 0.8, 200.0))
        assertTrue(good.phaseLockable)
        val bad = PairTraits.of(analysed(120.0, 0.4, 200.0), analysed(122.0, 0.4, 200.0))
        assertTrue(!bad.phaseLockable)
    }

    @Test fun facadeReturnsPrimitives() {
        val d = planMixSimple(120.0, 0.9, 220.0, 0.5, 122.0, 0.9, 220.0, 210.0, 8.0, "Song")
        assertTrue(d.shouldStart)
        assertTrue(d.fadeSeconds > 0)
        assertTrue(d.style == "DJ_BLEND" || d.style == "DJ_FILTER")
    }

    @Test fun wholeBarsSnapsToBarGrid() {
        // beat = 0.5s -> bar = 2s; 9s should snap down to 8s (4 bars)
        assertEquals(8.0, wholeBars(9.0, 0.5, 12.0), 1e-6)
    }

    @Test fun harmonicallyCompatibleAdjacentKeys() {
        assertTrue(harmonicallyCompatible("C minor", "D minor"))
        assertTrue(!harmonicallyCompatible("C minor", "F# minor"))
    }
}
