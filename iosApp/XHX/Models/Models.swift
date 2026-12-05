import Foundation

struct Track: Identifiable, Hashable {
    let id: String
    let title: String
    let artist: String
    let duration: TimeInterval
    var artworkHex: UInt32 = 0x2A2A34
}

struct Playlist: Identifiable, Hashable {
    let id: String
    let name: String
    let subtitle: String
    let trackCount: Int
}
