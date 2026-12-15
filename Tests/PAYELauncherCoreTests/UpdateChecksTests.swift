import Foundation
@testable import PAYELauncherCore
import Testing

struct DataVersionCheckTests {
    @Test func firstUseWhenNothingIsRecorded() {
        #expect(DataVersionCheck.evaluate(installed: "26.1.1", lastUsed: nil) == .firstUse)
        #expect(DataVersionCheck.evaluate(installed: "26.1.1", lastUsed: "") == .firstUse)
    }

    @Test func detectsUpgradeSameAndDowngrade() {
        #expect(DataVersionCheck.evaluate(installed: "26.1.10", lastUsed: "26.1.9") == .upgrade(from: "26.1.9"))
        #expect(DataVersionCheck.evaluate(installed: "26.1.9", lastUsed: "26.1.9") == .unchanged)
        #expect(DataVersionCheck.evaluate(installed: "25.2.1", lastUsed: "26.1.9") == .downgrade(from: "26.1.9"))
    }

    @Test func recordedVersionNeverGoesDown() {
        #expect(DataVersionCheck.highest("25.2.1", "26.1.9") == "26.1.9")
        #expect(DataVersionCheck.highest("26.1.10", "26.1.9") == "26.1.10")
        #expect(DataVersionCheck.highest("26.1.1", nil) == "26.1.1")
    }
}

struct UpdateCheckTests {
    let page = #"""
    <a href="/government/uploads/uploaded/hmrc/payetools-rti-26.1.26134.173934-linux.zip">Linux</a>
    <a href="/government/uploads/uploaded/hmrc/payetools-rti-26.1.26134.173934-osx.zip">Mac</a>
    """#

    @Test func readsTheLatestVersionFromTheGovUKPage() {
        #expect(BPTDownload.latestVersion(fromPage: page) == "26.1.26134.173934")
        #expect(BPTDownload.latestVersion(fromPage: "<p>nothing</p>") == nil)
    }

    @Test func reportsOnlyNewerBasicPAYEToolsVersions() {
        #expect(UpdateCheck.newerBPT(installed: "25.2.1", page: page) == "26.1.26134.173934")
        #expect(UpdateCheck.newerBPT(installed: "26.1.26134.173934", page: page) == nil)
        #expect(UpdateCheck.newerBPT(installed: "27.0.1", page: page) == nil)
        #expect(UpdateCheck.newerBPT(installed: nil, page: page) == "26.1.26134.173934")
    }

    @Test func checkerReportsANewerBasicPAYEToolsVersion() {
        let checker = UpdateChecker(fetch: { _ in Data(page.utf8) })
        let report = checker.check(installedBPT: "25.2.1")
        #expect(report.newBPTVersion == "26.1.26134.173934")
        #expect(!report.incomplete)
    }

    @Test func checkerMarksAMissingAnswerAsIncomplete() {
        let report = UpdateChecker(fetch: { _ in nil }).check(installedBPT: "25.2.1")
        #expect(report.isEmpty)
        #expect(report.incomplete)
    }
}

struct UpdatePreferencesTests {
    @Test func updateChecksAreOnByDefaultAndCanBeTurnedOff() {
        let suite = "paye-launcher-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = Preferences(defaults: defaults)
        #expect(prefs.checksForUpdates)
        prefs.checksForUpdates = false
        #expect(!prefs.checksForUpdates)
        #expect(prefs.highestBPTVersion == nil)
        prefs.highestBPTVersion = "26.1.1"
        #expect(prefs.highestBPTVersion == "26.1.1")
    }
}
