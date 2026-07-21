import Foundation

/// Small pure cache used by accessibility-based scroll detection. A movement
/// is accepted only when the same target changes within the validity window.
struct TemporalMotionTracker<Key: Hashable> {
    private struct Entry {
        let signature: Int
        let timestamp: TimeInterval
    }

    private var entries: [Key: Entry] = [:]
    private let validityWindow: TimeInterval
    private let maximumEntries: Int

    init(validityWindow: TimeInterval = 5, maximumEntries: Int = 128) {
        self.validityWindow = validityWindow
        self.maximumEntries = max(maximumEntries, 1)
    }

    var entryCount: Int { entries.count }

    mutating func record(
        key: Key,
        signature: Int,
        timestamp: TimeInterval
    ) -> Bool {
        let previous = entries[key]
        entries[key] = Entry(signature: signature, timestamp: timestamp)
        pruneIfNeeded(now: timestamp)

        guard let previous,
              timestamp >= previous.timestamp,
              timestamp - previous.timestamp < validityWindow else { return false }
        return signature != previous.signature
    }

    private mutating func pruneIfNeeded(now: TimeInterval) {
        guard entries.count > maximumEntries else { return }

        let staleAge = max(validityWindow * 6, 30)
        entries = entries.filter { now - $0.value.timestamp < staleAge }
        guard entries.count > maximumEntries else { return }

        let excess = entries.count - maximumEntries
        let oldestKeys = entries
            .sorted { $0.value.timestamp < $1.value.timestamp }
            .prefix(excess)
            .map(\.key)
        for key in oldestKeys {
            entries.removeValue(forKey: key)
        }
    }
}
