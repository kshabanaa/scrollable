import Foundation

/// Small pure cache used by accessibility-based scroll detection. It retains a
/// baseline for each target so a short scroll after an idle period can still be
/// compared with the last observed layout.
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

        guard let previous, timestamp >= previous.timestamp else { return false }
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

/// Retains a very short confirmation window after accessibility has observed
/// movement. Dynamic web views may update their accessibility tree less often
/// than their rendered scroll position; this lets a verified scroll continue
/// through that gap without treating an unverified static area as scrollable.
struct RecentMotionGate<Key: Hashable> {
    private struct Entry {
        let direction: Int
        let timestamp: TimeInterval
    }

    private var entries: [Key: Entry] = [:]
    private let continuityWindow: TimeInterval
    private let maximumEntries: Int

    init(
        continuityWindow: TimeInterval = 0.12,
        maximumEntries: Int = 128
    ) {
        self.continuityWindow = max(continuityWindow, 0)
        self.maximumEntries = max(maximumEntries, 1)
    }

    mutating func recordMovement(
        for key: Key,
        direction: Int,
        timestamp: TimeInterval
    ) {
        guard direction != 0 else { return }
        entries[key] = Entry(direction: direction, timestamp: timestamp)
        prune(now: timestamp)
    }

    mutating func allows(
        key: Key,
        direction: Int,
        timestamp: TimeInterval
    ) -> Bool {
        guard direction != 0,
              let entry = entries[key],
              entry.direction == direction,
              timestamp >= entry.timestamp,
              timestamp - entry.timestamp <= continuityWindow else {
            return false
        }
        prune(now: timestamp)
        return true
    }

    private mutating func prune(now: TimeInterval) {
        let staleAge = max(continuityWindow * 4, 1)
        entries = entries.filter { now - $0.value.timestamp <= staleAge }
        guard entries.count > maximumEntries else { return }

        let overflow = entries.count - maximumEntries
        let oldestKeys = entries
            .sorted { $0.value.timestamp < $1.value.timestamp }
            .prefix(overflow)
            .map(\.key)
        for key in oldestKeys {
            entries.removeValue(forKey: key)
        }
    }
}
