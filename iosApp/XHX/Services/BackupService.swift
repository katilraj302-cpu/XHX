import Foundation

/// A portable snapshot of everything the user can export / import, mirroring
/// Dial's "Export data" / "Import data" (settings, likes, history, counters).
struct Backup: Codable {
    var app = "XHX"
    var version = 1
    var exportedAt = Date()

    var settings: Settings?
    var favorites: [StoredTrack] = []
    var recent: [StoredTrack] = []
    var playCounts: [String: Int] = [:]
    var events: [PlayEvent] = []
    var recentSearches: [String] = []

    struct Settings: Codable {
        var aiMixEnabled: Bool
        var crossfadeSeconds: Double
        var shuffleEnabled: Bool
        var repeatAll: Bool
    }
}

enum BackupError: LocalizedError {
    case badFile

    var errorDescription: String? {
        switch self {
        case .badFile: return "This file is not a valid XHX backup."
        }
    }
}

enum BackupService {
    static func make(current: Backup.Settings,
                     history: HistoryStore,
                     recentSearches: [String]) -> Backup {
        Backup(
            settings: current,
            favorites: history.favorites.map(StoredTrack.init),
            recent: history.recent.map(StoredTrack.init),
            playCounts: history.playCounts,
            events: history.events,
            recentSearches: recentSearches
        )
    }

    static func encode(_ backup: Backup) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(backup)
    }

    static func decode(_ data: Data) throws -> Backup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let b = try? decoder.decode(Backup.self, from: data) else {
            throw BackupError.badFile
        }
        return b
    }
}
