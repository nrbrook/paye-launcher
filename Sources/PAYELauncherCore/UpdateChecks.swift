import Foundation

/// What PAYE Launcher knows about the version of Basic PAYE Tools that last opened the data.
public enum DataVersionCheck: Equatable, Sendable {
    /// No earlier version is recorded.
    case firstUse
    case unchanged
    /// The installed version is newer. The database may change at start-up.
    case upgrade(from: String)
    /// The installed version is older than one that already opened the data.
    case downgrade(from: String)

    public static func evaluate(installed: String, lastUsed: String?) -> DataVersionCheck {
        guard let lastUsed, !lastUsed.isEmpty else { return .firstUse }
        switch BPTInstallation.compareVersions(installed, lastUsed) {
        case .orderedSame: return .unchanged
        case .orderedDescending: return .upgrade(from: lastUsed)
        case .orderedAscending: return .downgrade(from: lastUsed)
        }
    }

    /// The version to record after a start: never lower than the version recorded before.
    public static func highest(_ installed: String, _ recorded: String?) -> String {
        guard let recorded, BPTInstallation.compareVersions(recorded, installed) == .orderedDescending else { return installed }
        return recorded
    }
}

/// The result of a check for newer versions.
public struct UpdateReport: Equatable, Sendable {
    public var newBPTVersion: String?
    public var newAppVersion: String?
    public var appReleaseURL: URL?
    /// True when GOV.UK or GitHub did not answer, so the result may be missing something.
    public var incomplete: Bool

    public init(newBPTVersion: String? = nil, newAppVersion: String? = nil, appReleaseURL: URL? = nil, incomplete: Bool = false) {
        self.newBPTVersion = newBPTVersion
        self.newAppVersion = newAppVersion
        self.appReleaseURL = appReleaseURL
        self.incomplete = incomplete
    }

    public var isEmpty: Bool { newBPTVersion == nil && newAppVersion == nil }
}

public enum UpdateCheck {
    public static let latestReleaseAPI = URL(string: "https://api.github.com/repos/nrbrook/paye-launcher/releases/latest")!
    public static let releasesPage = URL(string: "https://github.com/nrbrook/paye-launcher/releases/latest")!

    /// The version of Basic PAYE Tools that the GOV.UK page offers, if it is newer than `installed`.
    public static func newerBPT(installed: String?, page html: String) -> String? {
        guard let latest = BPTDownload.latestVersion(fromPage: html) else { return nil }
        guard let installed else { return latest }
        return BPTInstallation.compareVersions(latest, installed) == .orderedDescending ? latest : nil
    }

    /// The tag and page of the newest release, from the GitHub API answer.
    public static func latestAppRelease(fromJSON data: Data) -> (version: String, url: URL)? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = object["tag_name"] as? String else { return nil }
        let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        guard version.first?.isNumber == true else { return nil }
        let page = (object["html_url"] as? String).flatMap(URL.init(string:)) ?? releasesPage
        return (version, page)
    }

    /// True when `latest` is newer than `current`. A development build (no number) is never out of date.
    public static func isNewerApp(current: String, latest: String) -> Bool {
        guard current.first?.isNumber == true else { return false }
        return BPTInstallation.compareVersions(latest, current) == .orderedDescending
    }
}

/// Asks GOV.UK and GitHub for newer versions. Blocks, so call it from a background queue.
public struct UpdateChecker: Sendable {
    public var fetch: @Sendable (URL) -> Data?
    public var log: @Sendable (String) -> Void

    public init(
        fetch: @escaping @Sendable (URL) -> Data? = { HTTPFetch.get($0) },
        log: @escaping @Sendable (String) -> Void = { _ in }
    ) {
        self.fetch = fetch
        self.log = log
    }

    public func check(installedBPT: String?, appVersion: String) -> UpdateReport {
        var report = UpdateReport()
        if let data = fetch(BPTDownload.pageURL), let html = String(data: data, encoding: .utf8) {
            report.newBPTVersion = UpdateCheck.newerBPT(installed: installedBPT, page: html)
        } else {
            report.incomplete = true
            log("Update check: GOV.UK did not answer")
        }
        if let data = fetch(UpdateCheck.latestReleaseAPI), let release = UpdateCheck.latestAppRelease(fromJSON: data) {
            if UpdateCheck.isNewerApp(current: appVersion, latest: release.version) {
                report.newAppVersion = release.version
                report.appReleaseURL = release.url
            }
        } else {
            report.incomplete = true
            log("Update check: GitHub did not answer")
        }
        log("Update check: Basic PAYE Tools \(report.newBPTVersion ?? "current"), PAYE Launcher \(report.newAppVersion ?? "current")")
        return report
    }
}

/// A small blocking HTTPS GET, with a short time limit.
public enum HTTPFetch {
    public static func get(_ url: URL, timeout: TimeInterval = 15) -> Data? {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeout
        config.timeoutIntervalForResource = timeout * 2
        let session = URLSession(configuration: config)
        defer { session.finishTasksAndInvalidate() }
        var request = URLRequest(url: url)
        request.setValue("PAYE-Launcher", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json, text/html", forHTTPHeaderField: "Accept")
        let box = DataBox()
        let done = DispatchSemaphore(value: 0)
        session.dataTask(with: request) { data, response, error in
            if error == nil, (response as? HTTPURLResponse)?.statusCode == 200 { box.data = data }
            done.signal()
        }.resume()
        done.wait()
        return box.data
    }
}

private final class DataBox: @unchecked Sendable {
    var data: Data?
}
