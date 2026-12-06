import Foundation
import AVFoundation
import Combine

/// A real 7-band peaking equalizer + stereo balance, inserted into AVPlayer's
/// audio graph with an `MTAudioProcessingTap` (the only supported way to filter
/// samples that AVPlayer decodes). Gains are in dB; balance is -1 (left) … +1 (right).
final class PlayerEqualizer: ObservableObject {
    static let shared = PlayerEqualizer()

    /// Fixed band centres, like the phone's default layout.
    static let frequencies: [Double] = [60, 170, 350, 1000, 3500, 8000, 14000]
    static let bandCount = 7

    // MARK: Presets

    enum Preset: String, CaseIterable, Identifiable {
        case flat, acoustic, bassBoost, bassCut, classical, electronic
        case hipHop, jazz, lateNight, loudness, rock, smallSpeakers
        case spokenWord, trebleBoost, trebleCut, vocal, custom

        var id: String { rawValue }

        /// Gain (dB) for each of the 7 bands.
        var gains: [Double] {
            switch self {
            case .flat:          return [0, 0, 0, 0, 0, 0, 0]
            case .acoustic:      return [4, 3, 1, 1, 2, 3, 2]
            case .bassBoost:     return [8, 6, 3, 0, 0, 0, 0]
            case .bassCut:       return [-8, -6, -3, 0, 0, 0, 0]
            case .classical:     return [4, 3, 2, 0, 2, 3, 4]
            case .electronic:    return [5, 4, 2, 0, 1, 3, 4]
            case .hipHop:        return [6, 5, 2, 0, 1, 2, 3]
            case .jazz:          return [3, 2, 1, 2, 1, 2, 3]
            case .lateNight:     return [2, 3, 4, 2, 0, -1, -2]
            case .loudness:      return [6, 4, 1, 0, 1, 3, 5]
            case .rock:          return [5, 3, 0, -1, 1, 4, 5]
            case .smallSpeakers: return [6, 5, 3, 1, 0, -1, 0]
            case .spokenWord:    return [-3, -2, 0, 3, 4, 3, 1]
            case .trebleBoost:   return [0, 0, 0, 0, 3, 6, 8]
            case .trebleCut:     return [0, 0, 0, 0, -3, -6, -8]
            case .vocal:         return [-2, -1, 0, 4, 5, 3, 1]
            case .custom:        return [0, 0, 0, 0, 0, 0, 0]
            }
        }

        /// Real Dial string key for the preset name.
        var labelKey: String {
            switch self {
            case .flat: return "eq_preset_flat"
            case .acoustic: return "eq_preset_acoustic"
            case .bassBoost: return "eq_preset_bass_boost"
            case .bassCut: return "eq_preset_bass_cut"
            case .classical: return "eq_preset_classical"
            case .electronic: return "eq_preset_electronic"
            case .hipHop: return "eq_preset_hip_hop"
            case .jazz: return "eq_preset_jazz"
            case .lateNight: return "eq_preset_late_night"
            case .loudness: return "eq_preset_loudness"
            case .rock: return "eq_preset_rock"
            case .smallSpeakers: return "eq_preset_small_speakers"
            case .spokenWord: return "eq_preset_spoken_word"
            case .trebleBoost: return "eq_preset_treble_boost"
            case .trebleCut: return "eq_preset_treble_cut"
            case .vocal: return "eq_preset_vocal"
            case .custom: return "eq_preset_custom"
            }
        }
    }

    // MARK: Settings (published for the EQ screen)

    @Published private(set) var enabled: Bool
    @Published private(set) var preset: Preset
    @Published private(set) var gains: [Double]
    @Published private(set) var balance: Double

    /// Snapshots read on the realtime audio thread (plain values, no Combine).
    private(set) var liveEnabled: Bool = false
    private(set) var liveGains: [Double] = Array(repeating: 0, count: bandCount)
    private(set) var liveBalance: Double = 0
    /// Bumped whenever the curve changes, so the tap can rebuild its coefficients.
    private(set) var version: Int = 0

    private let enabledKey = "xhx.eq.enabled"
    private let presetKey = "xhx.eq.preset"
    private let gainsKey = "xhx.eq.gains"
    private let balanceKey = "xhx.eq.balance"

    private init() {
        enabled = UserDefaults.standard.bool(forKey: enabledKey)
        let chosen = Preset(rawValue: UserDefaults.standard.string(forKey: presetKey) ?? "") ?? .flat
        preset = chosen
        if let g = UserDefaults.standard.array(forKey: gainsKey) as? [Double], g.count == Self.bandCount {
            gains = g
        } else {
            gains = chosen.gains
        }
        balance = UserDefaults.standard.double(forKey: balanceKey)
        syncLive()
    }

    // MARK: Mutations

    func setEnabled(_ on: Bool) { enabled = on; persist(); syncLive() }

    func select(_ p: Preset) {
        preset = p
        if p != .custom { gains = p.gains }
        persist(); syncLive()
    }

    /// Called when the user drags a band — the curve becomes "Custom".
    func setGain(_ db: Double, at index: Int) {
        guard gains.indices.contains(index) else { return }
        gains[index] = max(-12, min(12, db))
        preset = .custom
        persist(); syncLive()
    }

    func setBalance(_ b: Double) {
        balance = max(-1, min(1, b))
        persist(); syncLive()
    }

    func reset() {
        preset = .flat
        gains = Preset.flat.gains
        balance = 0
        persist(); syncLive()
    }

    private func persist() {
        let d = UserDefaults.standard
        d.set(enabled, forKey: enabledKey)
        d.set(preset.rawValue, forKey: presetKey)
        d.set(gains, forKey: gainsKey)
        d.set(balance, forKey: balanceKey)
    }

    private func syncLive() {
        liveEnabled = enabled
        liveGains = gains
        liveBalance = balance
        version &+= 1
    }

    // MARK: Attaching to a player item

    /// Wrap the item's audio in an EQ tap. Safe to call always — when the EQ is
    /// disabled the tap simply passes the samples through untouched.
    func attach(to item: AVPlayerItem) {
        // Find the audio track (synchronous load — this runs on a background task).
        let track: AVAssetTrack? = item.asset.tracks(withMediaType: .audio).first
        guard let assetTrack = track else { return }

        let state = TapState()
        state.eq = self

        var callbacks = MTAudioProcessingTapCallbacks(
            version: kMTAudioProcessingTapCallbacksVersion_0,
            clientInfo: Unmanaged.passRetained(state).toOpaque()
        ) { _, clientInfo, tapStorage in
            tapStorage.pointee = clientInfo
        } finalize: { tap in
            let storage = MTAudioProcessingTapGetStorage(tap)
            Unmanaged<TapState>.fromOpaque(storage).release()
        } prepare: { tap, _, format in
            let storage = MTAudioProcessingTapGetStorage(tap)
            let s = Unmanaged<TapState>.fromOpaque(storage).takeUnretainedValue()
            s.prepare(format: format.pointee)
        } unprepare: { _ in
        } process: { tap, frames, _, bufferList, framesOut, flagsOut in
            let storage = MTAudioProcessingTapGetStorage(tap)
            let s = Unmanaged<TapState>.fromOpaque(storage).takeUnretainedValue()
            let err = MTAudioProcessingTapGetSourceAudio(tap, frames, bufferList, flagsOut, nil, framesOut)
            if err == noErr { s.process(frames: frames, bufferList: bufferList) }
        }

        var tap: Unmanaged<MTAudioProcessingTap>?
        let status = MTAudioProcessingTapCreate(
            kCFAllocatorDefault, &callbacks,
            kMTAudioProcessingTapCreationFlag_PostEffects, &tap)
        guard status == noErr, let created = tap?.takeRetainedValue() else { return }

        let params = AVMutableAudioMixInputParameters(track: assetTrack)
        params.audioTapProcessor = created

        let mix = AVMutableAudioMix()
        mix.inputParameters = [params]
        item.audioMix = mix
    }
}

// MARK: - Realtime DSP

/// Per-item DSP state, owned by the tap (kept alive via the tap's storage pointer).
private final class TapState {
    weak var eq: PlayerEqualizer?

    private var sampleRate: Double = 44100
    private var isFloat = false
    private var channels = 2
    private var nonInterleaved = false

    private var seenVersion = -1
    private var disabled = true

    // 7 peaking bands per channel, direct-form-I biquads.
    private var bands: [Biquad] = []

    func prepare(format: AudioStreamBasicDescription) {
        sampleRate = format.mSampleRate > 0 ? format.mSampleRate : 44100
        isFloat = (format.mFormatFlags & kAudioFormatFlagIsFloat) != 0
        channels = Int(format.mChannelsPerFrame)
        nonInterleaved = (format.mFormatFlags & kAudioFormatFlagIsNonInterleaved) != 0
        seenVersion = -1
    }

    func process(frames: CMItemCount, bufferList: UnsafeMutablePointer<AudioBufferList>) {
        guard let eq = eq, eq.liveEnabled, isFloat else { return }

        if eq.version != seenVersion {
            seenVersion = eq.version
            rebuild(gains: eq.liveGains, balance: eq.liveBalance)
        }
        disabled = false

        let abl = UnsafeMutableAudioBufferListPointer(bufferList)
        for (i, buffer) in abl.enumerated() {
            guard let mData = buffer.mData else { continue }
            let count = Int(buffer.mDataByteSize) / MemoryLayout<Float>.size
            guard count > 0 else { continue }
            let ptr = mData.assumingMemoryBound(to: Float.self)
            let channel = nonInterleaved ? i : 0
            filter(ptr, count: count, channel: channel)
        }
    }

    private func rebuild(gains: [Double], balance: Double) {
        let n = PlayerEqualizer.bandCount
        let q = 1.0
        bands = Array(repeating: Biquad(), count: max(1, channels) * n)
        // Left / right gains from balance (-1 … +1).
        let leftGain = balance >= 0 ? 1.0 : pow(10, balance * 6 / 20)   // up to -6 dB
        let rightGain = balance <= 0 ? 1.0 : pow(10, -balance * 6 / 20)
        for c in 0..<max(1, channels) {
            let chanGain = c == 0 ? leftGain : (c == 1 ? rightGain : 1.0)
            for b in 0..<n {
                let g = (gains.indices.contains(b) ? gains[b] : 0) + dbFrom(chanGain)
                bands[c * n + b] = Biquad.peaking(
                    freq: PlayerEqualizer.frequencies[b], gainDb: g, q: q, sampleRate: sampleRate)
            }
        }
    }

    private func dbFrom(_ linear: Double) -> Double {
        linear <= 0 ? -60 : 20 * log10(linear)
    }

    private func filter(_ ptr: UnsafeMutablePointer<Float>, count: Int, channel: Int) {
        let n = PlayerEqualizer.bandCount
        let base = min(channel, max(0, channels - 1)) * n
        for i in 0..<count {
            var v = Double(ptr[i])
            for b in 0..<n {
                v = bands[base + b].process(v)
            }
            ptr[i] = Float(v)
        }
    }
}

/// One peaking biquad (RBJ cookbook), direct form I.
private struct Biquad {
    var b0 = 1.0, b1 = 0.0, b2 = 0.0, a1 = 0.0, a2 = 0.0
    var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0

    mutating func process(_ x: Double) -> Double {
        let y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2 = x1; x1 = x
        y2 = y1; y1 = y
        return y
    }

    static func peaking(freq: Double, gainDb: Double, q: Double, sampleRate: Double) -> Biquad {
        var f = Biquad()
        guard sampleRate > 0, freq > 0, freq < sampleRate / 2 else { return f }
        if abs(gainDb) < 0.01 { return f }
        let A = pow(10.0, gainDb / 40.0)
        let w0 = 2.0 * Double.pi * freq / sampleRate
        let alpha = sin(w0) / (2.0 * q)
        let cw = cos(w0)
        let b0 = 1 + alpha * A
        let b1 = -2 * cw
        let b2 = 1 - alpha * A
        let a0 = 1 + alpha / A
        let a1 = -2 * cw
        let a2 = 1 - alpha / A
        f.b0 = b0 / a0; f.b1 = b1 / a0; f.b2 = b2 / a0
        f.a1 = a1 / a0; f.a2 = a2 / a0
        return f
    }
}
