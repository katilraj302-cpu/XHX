import Foundation
import Combine

/// Offline downloads: resolves a track's audio URL, saves it under Documents and
/// plays from disk afterwards. Mirrors Dial's `download` package.
final class DownloadManager: ObservableObject {
    static let shared = DownloadManager()

    @Published private(set) var downloaded: [YTTrack] = []
    @Published private(set) var downloading: Set<String> = []
    @Published var lastError: String?
    @Published var downloadQuality: AudioQuality {
        didSet { UserDefaults.standard.set(downloadQuality.rawValue, forKey: "xhx.downloadQuality") }
    }

    /// id -> (stored track, on-disk filename, mime type)
    private var entries: [String: Entry] = [:]
    private let indexKey = "xhx.downloads.v1"

    struct Entry: Codable {
        let track: StoredTrack
        let file: String
        let mime: String
    }

    private var session: URLSession {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 30
        return URLSession(configuration: c)
    }

    private init() {
        downloadQuality = AudioQuality(rawValue: UserDefaults.standard.string(forKey: "xhx.downloadQuality") ?? "") ?? .high
        load()
    }

    // MARK: Queries

    private var folder: URL {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("XHXDownloads", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    func isDownloaded(_ t: YTTrack) -> Bool { entries[t.id] != nil }

    func mimeType(for t: YTTrack) -> String? { entries[t.id]?.mime }

    func localURL(for t: YTTrack) -> URL? {
        guard let e = entries[t.id] else { return nil }
        let url = folder.appendingPathComponent(e.file)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func progress(for t: YTTrack) -> Double { downloading.contains(t.id) ? 0.5 : (isDownloaded(t) ? 1 : 0) }

    /// Total bytes used by downloaded files.
    var storageBytes: Int64 {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
        var total: Int64 = 0
        for u in items {
            if let s = try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize { total += Int64(s) }
        }
        return total
    }

    func removeAll() {
        for (_, e) in entries {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(e.file))
        }
        entries.removeAll()
        downloaded = []
        save()
    }

    // MARK: Actions

    func download(_ t: YTTrack) {
        guard !isDownloaded(t), !downloading.contains(t.id) else { return }
        downloading.insert(t.id)
        lastError = nil
        Task { @MainActor in
            let saved = AudioQuality.current
            AudioQuality.current = downloadQuality
            defer { AudioQuality.current = saved }
            do {
                let audio = try await SourceRegistry.shared.resolveAudio(for: t)
                if audio.url.isFileURL { finish(t, file: nil, mime: audio.mimeType); return }
                let (tmp, resp) = try await session.download(from: audio.url)
                guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    throw StreamError.http((resp as? HTTPURLResponse)?.statusCode ?? -1)
                }
                let ext = audio.mimeType.contains("mpeg") ? "mp3" : "m4a"
                let name = Self.safe(t.id) + "." + ext
                let dest = folder.appendingPathComponent(name)
                try? FileManager.default.removeItem(at: dest)
                try FileManager.default.moveItem(at: tmp, to: dest)
                finish(t, file: name, mime: audio.mimeType)
            } catch {
                downloading.remove(t.id)
                lastError = "Download failed: \(error.localizedDescription)"
            }
        }
    }

    private func finish(_ t: YTTrack, file: String?, mime: String) {
        if let file = file {
            entries[t.id] = Entry(track: StoredTrack(t), file: file, mime: mime)
            if !downloaded.contains(where: { $0.id == t.id }) { downloaded.insert(t, at: 0) }
        }
        downloading.remove(t.id)
        save()
    }

    func remove(_ t: YTTrack) {
        guard let e = entries[t.id] else { return }
        try? FileManager.default.removeItem(at: folder.appendingPathComponent(e.file))
        entries[t.id] = nil
        downloaded.removeAll { $0.id == t.id }
        save()
    }

    // MARK: Persistence

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: indexKey),
              let map = try? JSONDecoder().decode([String: Entry].self, from: data) else { return }
        entries = map
        downloaded = map.values.map { $0.track.track }
        downloaded.sort { $0.title < $1.title }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(entries) {
            UserDefaults.standard.set(data, forKey: indexKey)
        }
    }

    private static func safe(_ s: String) -> String {
        s.map { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" ? $0 : "_" }.map(String.init).joined()
    }
}
