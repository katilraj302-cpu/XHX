import Foundation
import AVFoundation
import Combine
import MediaPlayer

/// Playback + AI Mix engine.
///
/// Two AVPlayer "decks" let us crossfade between tracks: the active deck plays the
/// current song, the standby deck is pre-resolved and started at the planned cue
/// point, then an equal-power volume ramp blends one into the other while the
/// incoming deck is optionally rate-matched for a beat-matched transition.
@MainActor
final class PlayerModel: ObservableObject {

    // Published state for the UI
    @Published var current: YTTrack?
    @Published var isPlaying = false
    @Published var progress: Double = 0
    @Published var duration: Double = 0
    @Published var aiMixEnabled = true
    /// AI Mix (beta): length of the hook segment played per track (seconds).
    @Published var aiMixClipSeconds: Double = 50
    @Published var status: String = ""
    @Published var mixActive = false
    @Published var mixSecondsLeft: Double = 0
    @Published var isBuffering = false

    /// Repeat behaviour, mirroring Dial's repeat button (off → all → one).
    enum RepeatMode: String, CaseIterable, Identifiable {
        case off, all, one
        var id: String { rawValue }
    }

    // Settings
    @Published var crossfadeSeconds: Double = 12
    @Published var shuffleEnabled = false
    @Published var repeatAll = true
    @Published var repeatMode: RepeatMode = .all {
        didSet { repeatAll = (repeatMode != .off) }
    }
    @Published var playbackRate: Float = 1.0
    @Published var audioQuality: AudioQuality = AudioQuality.current

    // Sleep timer
    @Published var sleepTimerEndsAt: Date?
    @Published var sleepTimerRemaining: Double = 0

    private let deckA = AVPlayer()
    private let deckB = AVPlayer()
    private var activeIsA = true
    private var active: AVPlayer { activeIsA ? deckA : deckB }
    private var standby: AVPlayer { activeIsA ? deckB : deckA }

    private var queue: [YTTrack] = []
    private var index = 0
    private var ticker: Timer?
    private var fadeTimer: Timer?
    private var analyzing: Set<String> = []
    /// Analyses keyed by track id, so a preloaded next track already knows its hook.
    private var analysisCache: [String: TrackAnalysisLite] = [:]
    /// Absolute time (in the current track) at which AI Mix should hand over.
    private var mixBoundary: Double?
    /// Start of the current hook segment, if AI Mix is playing one.
    private var highlightStart: Double?
    /// Track ids played or suggested during this app session (for "Don't repeat songs").
    private var sessionPlayed: Set<String> = []

    /// Dial's "Don't repeat songs in current session" preference.
    private var dontRepeatSongsPref: Bool {
        UserDefaults.standard.bool(forKey: "xhx.dontRepeatSongs")
    }

    private var outgoingAnalysis: TrackAnalysisLite?
    private var incomingAnalysis: TrackAnalysisLite?
    private var standbyTrack: YTTrack?
    private var standbyReady = false
    private var mixScheduled = false
    private var fadeStarted = false
    private var fadeStartTime: Date?
    private var plannedFade: Double = 12
    private var advancing = false

    init() {
        configureSession()
        deckA.volume = 1
        deckB.volume = 0
        startTicker()
        setupRemoteCommands()
    }

    // MARK: Session

    private func configureSession() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .default, options: [])
        try? s.setActive(true)
    }

    // MARK: Remote controls (lock screen / Control Center)

    private func setupRemoteCommands() {
        let c = MPRemoteCommandCenter.shared()
        c.playCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            if !self.isPlaying { self.togglePlay() }
            return .success
        }
        c.pauseCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            if self.isPlaying { self.togglePlay() }
            return .success
        }
        c.togglePlayPauseCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            self.togglePlay()
            return .success
        }
        c.nextTrackCommand.addTarget { [weak self] _ in
            self?.next(); return .success
        }
        c.previousTrackCommand.addTarget { [weak self] _ in
            self?.previous(); return .success
        }
        c.changePlaybackPositionCommand.addTarget { [weak self] e in
            guard let self,
                  let ev = e as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            self.seek(to: ev.positionTime)
            return .success
        }
    }

    /// Publish now-playing metadata to the lock screen / Control Center.
    private func updateNowPlayingInfo() {
        var info: [String: Any] = [
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: progress,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(playbackRate) : 0,
        ]
        if let t = current {
            info[MPMediaItemPropertyTitle] = t.title
            info[MPMediaItemPropertyArtist] = t.artist
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    // MARK: Public controls

    func setQueue(_ tracks: [YTTrack], startAt i: Int = 0) {
        queue = tracks
        index = max(0, min(i, tracks.count - 1))
        guard !tracks.isEmpty else { return }
        Task { await load(tracks[index], autoPlay: true) }
    }

    func playTrack(_ track: YTTrack, in list: [YTTrack]) {
        queue = list
        index = list.firstIndex(of: track) ?? 0
        Task { await load(track, autoPlay: true) }
    }

    /// Start a YouTube Music radio (auto-mix) seeded from this song.
    func startRadio(_ track: YTTrack) {
        guard track.sourceID == SourceID.youtube else { return }
        status = L.t("cast_expanded_controller_loading")
        Task {
            if let list = try? await InnerTube.shared.radio(forVideoId: track.rawID), !list.isEmpty {
                var radio = list
                if self.dontRepeatSongsPref {
                    let fresh = list.filter { !self.sessionPlayed.contains($0.id) }
                    if !fresh.isEmpty { radio = fresh }
                }
                for t in radio { self.sessionPlayed.insert(t.id) }
                setQueue(radio)
            } else {
                status = ""
                next()
            }
        }
    }

    func togglePlay() {
        if isPlaying {
            active.pause()
            isPlaying = false
        } else {
            active.play()
            active.rate = playbackRate
            isPlaying = true
        }
        updateNowPlayingInfo()
    }

    /// Playback speed (0.5x – 2x), applied live while playing.
    func setRate(_ r: Float) {
        playbackRate = r
        if isPlaying { active.rate = r }
    }

    /// Streaming quality — stored so the format picker prefers it.
    func setAudioQuality(_ q: AudioQuality) {
        audioQuality = q
        AudioQuality.current = q
    }

    func next() {
        guard !queue.isEmpty else { return }
        if shuffleEnabled, queue.count > 2 {
            var n = Int.random(in: 0..<queue.count)
            if n == index { n = (n + 1) % queue.count }
            index = n
        } else {
            index = (index + 1) % queue.count
        }
        Task { await load(queue[index], autoPlay: true) }
    }

    func previous() {
        guard !queue.isEmpty else { return }
        index = (index - 1 + queue.count) % queue.count
        Task { await load(queue[index], autoPlay: true) }
    }

    /// The queue after the current item (for the "Up next" sheet).
    var upNext: [YTTrack] {
        guard queue.count > 1, index < queue.count - 1 else { return [] }
        return Array(queue[(index + 1)...])
    }

    /// Play a specific item from "Up next".
    func playUpNext(_ track: YTTrack) {
        if let i = queue.firstIndex(of: track) { index = i }
        Task { await load(track, autoPlay: true) }
    }

    /// Remove an item from the queue (never the currently playing one).
    func removeFromQueue(_ track: YTTrack) {
        guard let i = queue.firstIndex(of: track), i != index else { return }
        queue.remove(at: i)
        if i < index { index = max(0, index - 1) }
    }

    /// Insert a track to play immediately after the current one.
    func playNext(_ track: YTTrack) {
        guard !queue.isEmpty else { queue = [track]; index = 0; return }
        let at = min(queue.count, index + 1)
        queue.insert(track, at: at)
    }

    /// Append a track to the end of the queue.
    func addToQueue(_ track: YTTrack) {
        queue.append(track)
    }

    /// Move a track within the Up next list (drag to reorder).
    func moveUpNext(from offsets: IndexSet, to destination: Int) {
        guard index < queue.count else { return }
        var after = Array(queue[(index + 1)...])
        after.move(fromOffsets: offsets, toOffset: destination)
        queue = Array(queue[...index]) + after
    }

    func seek(to seconds: Double) {
        let t = CMTime(seconds: max(0, seconds), preferredTimescale: 600)
        active.seek(to: t)
    }

    // MARK: Sleep timer

    /// Fade out and pause when the timer runs out. `minutes` of 0 turns it off.
    func setSleepTimer(minutes: Int) {
        if minutes <= 0 {
            sleepTimerEndsAt = nil
            sleepTimerRemaining = 0
            return
        }
        sleepTimerEndsAt = Date().addingTimeInterval(Double(minutes) * 60)
        sleepTimerRemaining = Double(minutes) * 60
    }

    func cancelSleepTimer() {
        sleepTimerEndsAt = nil
        sleepTimerRemaining = 0
    }

    private func updateSleepTimer() {
        guard let endsAt = sleepTimerEndsAt else { return }
        let remaining = endsAt.timeIntervalSinceNow
        if remaining <= 0 {
            active.pause()
            isPlaying = false
            cancelSleepTimer()
        } else {
            sleepTimerRemaining = remaining
        }
    }

    // MARK: Loading

    private func load(_ track: YTTrack, autoPlay: Bool) async {
        advancing = false
        isBuffering = true
        status = "\(track.title) · \(L.t("cast_expanded_controller_loading"))"
        mixActive = false
        mixScheduled = false
        fadeStarted = false
        standbyReady = false
        standbyTrack = nil
        outgoingAnalysis = nil
        mixBoundary = nil
        highlightStart = nil
        current = track

        do {
            let audio = try await SourceRegistry.shared.resolveAudio(for: track)
            let item = AVPlayerItem(url: audio.url)
            item.audioTimePitchAlgorithm = .spectral
            PlayerEqualizer.shared.attach(to: item)
            active.replaceCurrentItem(with: item)
            active.volume = 1
            standby.pause()
            standby.volume = 0
            standby.replaceCurrentItem(with: nil)

            let known = analysisCache[track.id]
            duration = track.duration > 0 ? track.duration : audio.approxDuration
            progress = 0
            // Hook already known (preloaded) → start straight at the good part.
            if aiMixEnabled, let k = known, k.highlightLength >= 10 {
                _ = await active.seek(to: CMTime(seconds: k.highlightStart, preferredTimescale: 600))
                outgoingAnalysis = k
                highlightStart = k.highlightStart
                mixBoundary = k.highlightStart + k.highlightLength
                duration = max(10, k.highlightLength)
            }
            if autoPlay {
                active.play()
                active.rate = playbackRate
                isPlaying = true
            }
            isBuffering = false
            status = ""
            startTicker()
            if autoPlay { HistoryStore.shared.recordPlay(track) }
            sessionPlayed.insert(track.id)

            // Analyse (full track when AI Mix is on, so the hook can be found).
            let needFull = aiMixEnabled
            let fallbackDuration = duration
            let clipLen = aiMixClipSeconds
            Task.detached { [weak self] in
                guard let self else { return }
                let analysed = await AudioAnalysis.analyze(url: audio.url,
                                                           seconds: needFull ? 0 : 30,
                                                           clipSeconds: clipLen)
                let result = analysed ?? AudioAnalysis.fromMetadata(duration: fallbackDuration)
                await MainActor.run { self.applyAnalysis(result, for: track) }
            }
            await preloadNext()
        } catch {
            isBuffering = false
            status = "\(L.t("error_message_fallback")) \(error.localizedDescription)"
        }
    }

    /// Store a track's analysis; for the *current* track, jump to its hook when
    /// AI Mix (beta) is on and the hook wasn't known at load time.
    private func applyAnalysis(_ a: TrackAnalysisLite, for track: YTTrack) {
        analysisCache[track.id] = a
        guard current?.id == track.id else { return }
        if (outgoingAnalysis?.highlightLength ?? 0) < 10 { outgoingAnalysis = a }
        guard aiMixEnabled, a.highlightLength >= 10, mixBoundary == nil else { return }

        let t = active.currentTime().seconds
        // Still before the hook → jump straight to the good part.
        if !t.isFinite || t < a.highlightStart {
            active.seek(to: CMTime(seconds: a.highlightStart, preferredTimescale: 600))
        }
        highlightStart = a.highlightStart
        mixBoundary = a.highlightStart + a.highlightLength
        duration = max(10, a.highlightLength)
        progress = 0
    }

    private func preloadNext() async {
        guard aiMixEnabled, !queue.isEmpty, queue.count > 1 else { return }
        let ni = (index + 1) % queue.count
        let nextTrack = queue[ni]
        standbyTrack = nextTrack
        do {
            let audio = try await SourceRegistry.shared.resolveAudio(for: nextTrack)
            let item = AVPlayerItem(url: audio.url)
            item.audioTimePitchAlgorithm = .spectral
            PlayerEqualizer.shared.attach(to: item)
            standby.replaceCurrentItem(with: item)
            standby.volume = 0
            standbyReady = true
            let meta = nextTrack.duration > 0 ? nextTrack.duration : audio.approxDuration
            let analysed = await AudioAnalysis.analyze(url: audio.url,
                                                       seconds: aiMixEnabled ? 0 : 30,
                                                       clipSeconds: aiMixClipSeconds)
            let result = analysed ?? AudioAnalysis.fromMetadata(duration: meta)
            analysisCache[nextTrack.id] = result
            incomingAnalysis = result
        } catch {
            standbyReady = false
        }
    }

    // MARK: Tick — progress + mix scheduling

    private func startTicker() {
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func tick() {
        updateSleepTimer()
        guard let item = active.currentItem else { return }
        let t = active.currentTime().seconds
        let hs = highlightStart ?? 0
        if t.isFinite { progress = max(0, t - hs) }
        if duration <= 0 {
            let d = item.duration.seconds
            if d.isFinite && d > 0 { duration = d }
        }
        updateNowPlayingInfo()

        // AI Mix (beta) hands over at the end of the hook clip; otherwise at the
        // natural end of the track.
        let effEnd = mixBoundary ?? duration

        // End of the (effective) track → advance or repeat. When AI Mix already
        // scheduled a crossfade the fade itself advances, so we skip here.
        if !advancing, !mixActive, !fadeStarted, effEnd > 1, t.isFinite, t >= effEnd - 0.35 {
            if !(aiMixEnabled && mixScheduled) {
                handleTrackEnd()
                return
            }
        }

        guard aiMixEnabled, !mixScheduled, standbyReady, let next = standbyTrack else { return }
        guard effEnd > 0, t.isFinite else { return }

        let out = outgoingAnalysis ?? AudioAnalysis.fromMetadata(duration: duration)
        let inc = incomingAnalysis ?? AudioAnalysis.fromMetadata(duration: next.duration)
        let boundary = mixBoundary ?? planBoundary(out: out, duration: duration)
        guard boundary > 5 else { return }

        let decision = MixBridge.plan(out: out, incoming: inc, boundary: boundary,
                                      crossfadeSeconds: crossfadeSeconds, title: current?.title ?? "")
        guard decision.shouldStart else {
            // plain crossfade fallback
            scheduleFade(lead: min(6, max(3, boundary * 0.05)), fade: min(6, max(3, crossfadeSeconds / 2)),
                         rate: 1.0, cue: decision.incomingCueTime, bassSwap: false)
            mixScheduled = true
            return
        }
        let lead = max(1.0, decision.fadeSeconds)
        scheduleFade(lead: lead, fade: decision.fadeSeconds, rate: decision.incomingPlaybackRate,
                     cue: decision.incomingCueTime, bassSwap: decision.bassSwap)
        mixScheduled = true
    }

    private func planBoundary(out: TrackAnalysisLite, duration: Double) -> Double {
        // Prefer an analyzed content end; otherwise transition near the outro.
        if out.contentEnd > 5 && out.contentEnd <= duration + 1 { return out.contentEnd }
        if out.outroStart > 5 { return out.outroStart }
        return max(0, duration - 2)
    }

    private func scheduleFade(lead: Double, fade: Double, rate: Double, cue: Double, bassSwap: Bool) {
        let handover = mixBoundary ?? duration
        let startAt = max(0, handover - lead)
        plannedFade = fade
        fadeStartTime = nil

        // Watch until we reach the start point, then run the blend.
        let watch = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] timer in
            Task { @MainActor in
                guard let self else { timer.invalidate(); return }
                let t = self.active.currentTime().seconds
                guard t.isFinite else { return }
                if t >= startAt - 0.05 {
                    timer.invalidate()
                    self.beginFade(fade: fade, rate: rate, cue: cue, bassSwap: bassSwap)
                }
            }
        }
        _ = watch
    }

    private func beginFade(fade: Double, rate: Double, cue: Double, bassSwap: Bool) {
        guard standbyReady else { return }
        mixActive = true
        mixSecondsLeft = fade
        fadeStarted = true
        // AI Mix (beta): start the incoming track at its own hook too.
        let inHook = incomingAnalysis?.highlightStart ?? 0
        let start = inHook > 0 ? inHook : max(0, cue)
        standby.seek(to: CMTime(seconds: start, preferredTimescale: 600)) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.standby.rate = Float(rate)
                self.standby.play()
                self.fadeStartTime = Date()
                self.runFadeRamp(duration: fade)
            }
        }
    }

    private func runFadeRamp(duration fade: Double) {
        fadeTimer?.invalidate()
        let outDeck = active
        let inDeck = standby
        fadeTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] timer in
            Task { @MainActor in
                guard let self, let start = self.fadeStartTime else { timer.invalidate(); return }
                let t = min(1.0, Date().timeIntervalSince(start) / fade)
                // equal-power crossfade
                let gOut = cos(t * .pi / 2)
                let gIn = sin(t * .pi / 2)
                outDeck.volume = Float(gOut)
                inDeck.volume = Float(gIn)
                self.mixSecondsLeft = max(0, fade * (1 - t))
                if t >= 1.0 {
                    timer.invalidate()
                    self.finishFade()
                }
            }
        }
    }

    /// Cycle the repeat button: off → all → one → off.
    func cycleRepeat() {
        switch repeatMode {
        case .off: repeatMode = .all
        case .all: repeatMode = .one
        case .one: repeatMode = .off
        }
    }

    /// Called when the active deck reaches the end without a scheduled crossfade.
    private func handleTrackEnd() {
        guard !advancing else { return }
        switch repeatMode {
        case .one:
            active.seek(to: .zero)
            active.play()
            active.rate = playbackRate
            isPlaying = true
            progress = 0
        case .all:
            advancing = true
            next()
        case .off:
            if shuffleEnabled || index < queue.count - 1 {
                advancing = true
                next()
            } else {
                // Last track, repeat off → stop cleanly.
                active.pause()
                isPlaying = false
                updateNowPlayingInfo()
            }
        }
    }

    private func finishFade() {
        active.pause()
        active.volume = 0
        active.replaceCurrentItem(with: nil)
        // swap decks
        activeIsA.toggle()
        active.volume = 1
        isPlaying = true
        mixActive = false
        mixScheduled = false
        fadeStarted = false
        // advance queue
        if !queue.isEmpty {
            index = (index + 1) % queue.count
            current = queue[index]
        }
        outgoingAnalysis = incomingAnalysis
        if let inc = incomingAnalysis, inc.highlightLength >= 10 {
            highlightStart = inc.highlightStart
            mixBoundary = inc.highlightStart + inc.highlightLength
            duration = max(10, inc.highlightLength)
        } else {
            highlightStart = nil
            mixBoundary = nil
            duration = current?.duration ?? 0
        }
        progress = 0
        standbyReady = false
        Task { await preloadNext() }
    }
}
