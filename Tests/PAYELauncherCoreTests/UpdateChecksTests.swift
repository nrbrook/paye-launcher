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

    @Test func readsTheGitHubRelease() throws {
        let json = #"{"tag_name":"v2026.12.01","html_url":"https://github.com/nrbrook/paye-launcher/releases/tag/v2026.12.01"}"#
        let release = try #require(UpdateCheck.latestAppRelease(fromJSON: Data(json.utf8)))
        #expect(release.version == "2026.12.01")
        #expect(release.url.absoluteString.hasSuffix("v2026.12.01"))
        #expect(UpdateCheck.latestAppRelease(fromJSON: Data("{}".utf8)) == nil)
        #expect(UpdateCheck.latestAppRelease(fromJSON: Data(#"{"tag_name":"nightly"}"#.utf8)) == nil)
    }

    @Test func comparesAppVersions() {
        #expect(UpdateCheck.isNewerApp(current: "2026.11.27", latest: "2026.11.27.2"))
        #expect(!UpdateCheck.isNewerApp(current: "2026.11.27.2", latest: "2026.11.27.2"))
        #expect(!UpdateCheck.isNewerApp(current: "development", latest: "2026.11.27"))
    }

    @Test func checkerCombinesBothAnswers() {
        let checker = UpdateChecker(fetch: { url in
            if url == BPTDownload.pageURL { return Data(page.utf8) }
            return Data(#"{"tag_name":"2099.01.01"}"#.utf8)
        })
        let report = checker.check(installedBPT: "25.2.1", appVersion: "2026.11.27")
        #expect(report.newBPTVersion == "26.1.26134.173934")
        #expect(report.newAppVersion == "2099.01.01")
        #expect(!report.incomplete)
    }

    @Test func checkerMarksAMissingAnswerAsIncomplete() {
        let report = UpdateChecker(fetch: { _ in nil }).check(installedBPT: "25.2.1", appVersion: "2026.11.27")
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
