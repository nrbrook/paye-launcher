import Foundation

/// User settings of PAYE Launcher.
public struct Preferences {
    public static let runtimeKey = "runtime"
    public static let zoomKey = "pageZoom"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// The runtime that the user wants. The default is native.
    public var runtime: RuntimeKind {
        get { defaults.string(forKey: Self.runtimeKey).flatMap(RuntimeKind.init(rawValue:)) ?? .native }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Self.runtimeKey) }
    }

    /// Page zoom, from 0.5 to 3.0. The default is 1.0.
    public var pageZoom: Double {
        get {
            let value = defaults.double(forKey: Self.zoomKey)
            return value > 0 ? Self.clampZoom(value) : 1.0
        }
        nonmutating set { defaults.set(Self.clampZoom(newValue), forKey: Self.zoomKey) }
    }

    // MARK: Updates and data version

    /// Look for newer versions of Basic PAYE Tools and PAYE Launcher. The default is on.
    public var checksForUpdates: Bool {
        get { defaults.object(forKey: "checkForUpdates") as? Bool ?? true }
        nonmutating set { defaults.set(newValue, forKey: "checkForUpdates") }
    }

    public var lastUpdateCheck: Date? {
        get { defaults.object(forKey: "lastUpdateCheck") as? Date }
        nonmutating set { defaults.set(newValue, forKey: "lastUpdateCheck") }
    }

    /// The newest versions that the user was told about, so the same notice does not repeat.
    public var notifiedBPTVersion: String? {
        get { defaults.string(forKey: "notifiedBPTVersion") }
        nonmutating set { defaults.set(newValue, forKey: "notifiedBPTVersion") }
    }

    public var notifiedAppVersion: String? {
        get { defaults.string(forKey: "notifiedAppVersion") }
        nonmutating set { defaults.set(newValue, forKey: "notifiedAppVersion") }
    }

    /// The newest Basic PAYE Tools version that PAYE Launcher started on this data.
    public var highestBPTVersion: String? {
        get { defaults.string(forKey: "highestBPTVersion") }
        nonmutating set { defaults.set(newValue, forKey: "highestBPTVersion") }
    }

    public static func clampZoom(_ value: Double) -> Double {
        min(3.0, max(0.5, (value * 10).rounded() / 10))
    }
}
