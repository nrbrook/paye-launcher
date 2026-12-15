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

/// The result of a check for a newer version of Basic PAYE Tools.
/// PAYE Launcher updates itself with Sparkle, so the app is not part of this check.
public struct UpdateReport: Equatable, Sendable {
    public var newBPTVersion: String?
    /// True when GOV.UK did not answer, so the result may be missing something.
    public var incomplete: Bool

    public init(newBPTVersion: String? = nil, incomplete: Bool = false) {
        self.newBPTVersion = newBPTVersion
        self.incomplete = incomplete
    }

    public var isEmpty: Bool { newBPTVersion == nil }
}

public enum UpdateCheck {
    /// The version of Basic PAYE Tools that the GOV.UK page offers, if it is newer than `installed`.
    public static func newerBPT(installed: String?, page html: String) -> String? {
        guard let latest = BPTDownload.latestVersion(fromPage: html) else { return nil }
        guard let installed else { return latest }
        return BPTInstallation.compareVersions(latest, installed) == .orderedDescending ? latest : nil
    }
}

/// Asks GOV.UK for a newer Basic PAYE Tools. Blocks, so call it from a background queue.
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

    public func check(installedBPT: String?) -> UpdateReport {
        var report = UpdateReport()
        if let data = fetch(BPTDownload.pageURL), let html = String(data: data, encoding: .utf8) {
            report.newBPTVersion = UpdateCheck.newerBPT(installed: installedBPT, page: html)
        } else {
            report.incomplete = true
            log("Update check: GOV.UK did not answer")
        }
        log("Update check: Basic PAYE Tools \(report.newBPTVersion ?? "current")")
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
        request.setValue("text/html", forHTTPHeaderField: "Accept")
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
