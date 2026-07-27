import XCTest
@testable import Scrollable

final class SettingsStoreTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "ScrollableTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testDefaultsArePrivateAndConservative() {
        let settings = SettingsStore(defaults: defaults).load()
        XCTAssertFalse(settings.isEnabled)
        XCTAssertEqual(settings.feedbackMode, .soundAndHaptics)
        XCTAssertEqual(settings.eventSource, .coreGraphics)
        XCTAssertFalse(settings.keepsFeedbackVolumeConsistent)
        XCTAssertFalse(settings.hasCompletedOnboarding)
        XCTAssertTrue(settings.excludedBundleIdentifiers.isEmpty)
    }

    func testLegacySettingsMigrateOnce() {
        defaults.set(true, forKey: "enabled")
        defaults.set(false, forKey: "haptics")
        defaults.set(0.41, forKey: "volume")
        defaults.set(0.72, forKey: "density")
        defaults.set("wooden", forKey: "sound")

        let store = SettingsStore(defaults: defaults)
        let migrated = store.load()
        XCTAssertTrue(migrated.isEnabled)
        XCTAssertEqual(migrated.feedbackMode, .soundOnly)
        XCTAssertEqual(migrated.volume, 0.41)
        XCTAssertEqual(migrated.density, 0.72)
        XCTAssertEqual(migrated.selectedSound, .timber)
        XCTAssertTrue(migrated.hasCompletedOnboarding)
        XCTAssertEqual(
            defaults.integer(forKey: "settings.schemaVersion"),
            SettingsStore.currentSchemaVersion
        )
        XCTAssertEqual(store.load(), migrated)
    }

    func testPartialLegacySettingsKeepCurrentDefaultsForMissingValues() {
        defaults.set(true, forKey: "enabled")

        let migrated = SettingsStore(defaults: defaults).load()

        XCTAssertTrue(migrated.isEnabled)
        XCTAssertEqual(migrated.feedbackMode, .soundAndHaptics)
        XCTAssertEqual(migrated.volume, SettingsSnapshot.defaults.volume)
        XCTAssertEqual(migrated.density, SettingsSnapshot.defaults.density)
        XCTAssertEqual(migrated.selectedSound, SettingsSnapshot.defaults.selectedSound)
    }

    func testSaveRoundTripAndReset() {
        let store = SettingsStore(defaults: defaults)
        var expected = SettingsSnapshot.defaults
        expected.isEnabled = true
        expected.feedbackMode = .hapticsOnly
        expected.selectedSound = .orbit
        expected.keepsFeedbackVolumeConsistent = true
        expected.excludedBundleIdentifiers = ["com.example.Editor"]
        store.save(expected)
        XCTAssertEqual(store.load(), expected)
        XCTAssertEqual(store.reset(), .defaults)
        XCTAssertEqual(store.load(), .defaults)
    }

    func testVolumeConsistencySettingPersists() {
        let store = SettingsStore(defaults: defaults)
        var settings = SettingsSnapshot.defaults
        settings.keepsFeedbackVolumeConsistent = true

        store.save(settings)

        XCTAssertTrue(store.load().keepsFeedbackVolumeConsistent)
    }
}
