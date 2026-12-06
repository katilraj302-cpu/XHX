import SwiftUI

/// Dial's "speed dial": a persisted, ordered list of pinned tracks shown as
/// quick artwork tiles at the top of Home. Pins are stored as `StoredTrack`
/// so titles, artwork and ids survive relaunch.
final class SpeedDialStore: ObservableObject {
    static let shared = SpeedDialStore()

    @Published private(set) var pins: [YTTrack] = []
    private let key = "xhx.speeddial.pins"
    private let maxPins = 20

    private init() { load() }

    func contains(_ t: YTTrack) -> Bool { pins.contains { $0.id == t.id } }

    func add(_ t: YTTrack) {
        guard !contains(t) else { return }
        pins.append(t)
        if pins.count > maxPins { pins = Array(pins.prefix(maxPins)) }
        save()
    }

    func remove(_ t: YTTrack) {
        pins.removeAll { $0.id == t.id }
        save()
    }

    func toggle(_ t: YTTrack) { contains(t) ? remove(t) : add(t) }

    func move(from: IndexSet, to: Int) {
        pins.move(fromOffsets: from, toOffset: to)
        save()
    }

    func clear() { pins = []; save() }

    // MARK: Persistence

    private func save() {
        if let data = try? JSONEncoder().encode(pins.map(StoredTrack.init)) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let stored = try? JSONDecoder().decode([StoredTrack].self, from: data) else { return }
        pins = stored.map(\.track)
    }
}
