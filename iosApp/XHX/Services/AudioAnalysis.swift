import Foundation
import AVFoundation

/// Lightweight per-track analysis for AI Mix. Tempo/beat grid are derived from
/// the audio when a local decode is possible, and fall back to safe defaults so
/// mixing always has a usable grid.
struct TrackAnalysisLite {
    var bpm: Double = 0
    var beatConfidence: Double = 0
    var beatInterval: Double { bpm > 0 ? 60.0 / bpm : 0 }
    var duration: Double = 0
    var audibleStart: Double = 0
    var contentEnd: Double = 0
    var outroStart: Double = 0
    var cueCandidates: [Double] = []
    var energyMean: Double = 0

    var hasGrid: Bool { bpm > 0 && beatConfidence >= 0.2 }
}

enum AudioAnalysis {

    /// Analyse the first `seconds` of a local audio file (downloads when a URL is given).
    static func analyze(url: URL, seconds: Double = 30) async -> TrackAnalysisLite? {
        let local = await AudioCache.localFile(for: url)
        guard let fileURL = local else { return nil }
        return analyzeLocal(fileURL, seconds: seconds)
    }

    static func analyzeLocal(_ fileURL: URL, seconds: Double = 30) -> TrackAnalysisLite? {
        let asset = AVURLAsset(url: fileURL)
        guard let track = asset.tracks(withMediaType: .audio).first else { return nil }
        guard let reader = try? AVAssetReader(asset: asset) else { return nil }

        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
        reader.add(output)
        guard reader.startReading() else { return nil }

        let maxBuffers = 400
        var samples: [Float] = []
        var frames = 0
        var sampleRate = Int(AVAudioSession.sharedInstance().sampleRate)
        if sampleRate <= 0 { sampleRate = 44100 }
        let channels = 2
        let targetFrames = Int(seconds * Double(sampleRate)) * channels

        var buffers = 0
        while let sb = output.copyNextSampleBuffer(), buffers < maxBuffers {
            buffers += 1
            defer { CMSampleBufferInvalidate(sb) }
            guard let blockBuf = CMSampleBufferGetDataBuffer(sb) else { continue }
            var length = 0
            var dataPtr: UnsafeMutablePointer<Int8>?
            guard CMBlockBufferGetDataPointer(blockBuf, atOffset: 0, lengthAtOffsetOut: nil,
                                              totalLengthOut: &length, dataPointerOut: &dataPtr) == noErr,
                  let ptr = dataPtr else { continue }
            let floatCount = length / MemoryLayout<Float>.size
            ptr.withMemoryRebound(to: Float.self, capacity: floatCount) { fp in
                var i = 0
                while i < floatCount && frames < targetFrames {
                    samples.append(fp[i]); i += 1; frames += 1
                }
            }
            if frames >= targetFrames { break }
        }
        reader.cancelReading()
        guard !samples.isEmpty else { return nil }

        // mono downmix
        var mono = samples
        if channels > 1 {
            let n = samples.count / channels
            mono = (0..<n).map { c in
                var s: Float = 0
                for ch in 0..<channels { s += samples[c * channels + ch] }
                return s / Float(channels)
            }
        }
        return analyzePCM(mono, sampleRate: sampleRate)
    }

    /// Energy + onset + tempo (autocorrelation) — mirrors the Kotlin PcmAnalyzer.
    static func analyzePCM(_ x: [Float], sampleRate: Int) -> TrackAnalysisLite? {
        guard x.count > sampleRate / 2, sampleRate > 0 else { return nil }
        var a = TrackAnalysisLite()
        a.duration = Double(x.count) / Double(sampleRate)

        let win = max(1, Int(0.5 * Double(sampleRate)))
        let hop = max(1, win / 2)
        var energy: [Double] = []
        var i = 0
        var peak = 1e-9
        while i + win <= x.count {
            var sum = 0.0
            for j in i..<(i + win) { let s = Double(x[j]); sum += s * s }
            let rms = sqrt(sum / Double(win))
            peak = max(peak, rms)
            energy.append(rms)
            i += hop
        }
        guard energy.count > 4 else { return nil }
        energy = energy.map { min(1.0, $0 / peak) }

        a.energyMean = energy.reduce(0, +) / Double(energy.count)

        // audible start / content end
        let thr = (energy.max() ?? 0) * 0.12
        a.audibleStart = Double(energy.firstIndex(where: { $0 >= thr }) ?? 0) * Double(hop) / Double(sampleRate)
        let floor = (energy.max() ?? 0) * 0.08
        var endIdx = energy.count - 1
        while endIdx > 0 && energy[endIdx] < floor { endIdx -= 1 }
        a.contentEnd = Double(endIdx) * Double(hop) / Double(sampleRate)
        a.outroStart = max(0, a.contentEnd - 16)

        // onset envelope
        var onset: [Double] = []
        var prev = 0.0
        for e in energy { onset.append(max(0, e - prev)); prev = e }

        // tempo via autocorrelation
        let hopSec = Double(hop) / Double(sampleRate)
        let minLag = max(1, Int((60.0 / 200.0) / hopSec))
        let maxLag = min(onset.count - 1, max(2, Int((60.0 / 60.0) / hopSec)))
        if maxLag > minLag {
            let mean = onset.reduce(0, +) / Double(onset.count)
            let xc = onset.map { $0 - mean }
            var bestLag = 0
            var best = 0.0
            var total = 1e-9
            for lag in minLag...maxLag {
                var sum = 0.0
                var k = 0
                while k + lag < xc.count { sum += xc[k] * xc[k + lag]; k += 1 }
                sum /= Double(xc.count - lag)
                total += abs(sum)
                if sum > best { best = sum; bestLag = lag }
            }
            if bestLag > 0 {
                var bpm = 60.0 / (Double(bestLag) * hopSec)
                while bpm < 70 { bpm *= 2 }
                while bpm > 190 { bpm /= 2 }
                a.bpm = (bpm * 100).rounded() / 100
                a.beatConfidence = min(1.0, (best / (total / Double(maxLag - minLag + 1))) / 4.0)
            }
        }

        // cue candidates: energy rises after the audible start
        if energy.count > 3 {
            for k in 1..<(energy.count - 1) {
                let rise = energy[k + 1] - energy[k - 1]
                let t = Double(k) * Double(hop) / Double(sampleRate)
                if rise > 0.10 && energy[k] > 0.15 && t > a.audibleStart {
                    a.cueCandidates.append(t)
                }
            }
            a.cueCandidates = Array(a.cueCandidates.prefix(24))
        }
        return a
    }

    /// Metadata-only analysis used when audio is not (yet) decodable.
    static func fromMetadata(duration: Double) -> TrackAnalysisLite {
        var a = TrackAnalysisLite()
        a.duration = duration
        a.bpm = 0
        a.beatConfidence = 0
        a.audibleStart = 0
        a.contentEnd = max(0, duration)
        a.outroStart = max(0, duration - 16)
        return a
    }
}

/// Caches downloaded audio so it is decoded once.
enum AudioCache {
    static func localFile(for remote: URL) async -> URL? {
        if remote.isFileURL { return remote }
        let name = remote.absoluteString.md5 + ".m4a"
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("xhx-audio", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let dest = dir.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: dest.path) { return dest }
        do {
            let (tmp, _) = try await URLSession.shared.download(from: remote)
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.moveItem(at: tmp, to: dest)
            return dest
        } catch {
            return nil
        }
    }
}

extension String {
    var md5: String {
        // FNV-1a based short hash (not cryptographic) — good enough for cache keys.
        var hash: UInt64 = 1469598103934665603
        for b in self.utf8 { hash = (hash ^ UInt64(b)) &* 1099511628211 }
        return String(hash, radix: 16)
    }
}
