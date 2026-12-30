import Foundation

@MainActor
enum FirefoxBridgeManager {
    static let hostName = "cirropane"
    static let firefoxExtensionID = "{c7e4a9b2-6d1f-4e8a-9b3c-5f2a8d1e7c40}"

    private static var appSupportURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }

    static var stateFileURL: URL {
        appSupportURL.appendingPathComponent("CirroPane/firefox-bridge-state.json")
    }

    static var hostManifestURL: URL {
        appSupportURL.appendingPathComponent("Mozilla/NativeMessagingHosts/\(hostName).json")
    }

    static var bridgeExecutablePath: String {
        Bundle.main.bundleURL
            .appendingPathComponent("Contents/MacOS/CirroPaneBridge")
            .path
    }

    static var isHostManifestInstalled: Bool {
        FileManager.default.fileExists(atPath: hostManifestURL.path)
    }

    static func installHostManifest(store: AppSettingsStore) -> Result<String, Error> {
        let fm = FileManager.default
        let hostDir = hostManifestURL.deletingLastPathComponent()
        let manifestObj: [String: Any] = [
            "name": hostName,
            "description": "CirroPane for macOS static weather sync bridge for Firefox",
            "path": bridgeExecutablePath,
            "type": "stdio",
            "allowed_extensions": [firefoxExtensionID],
        ]

        do {
            try fm.createDirectory(at: hostDir, withIntermediateDirectories: true)
            let data = try JSONSerialization.data(withJSONObject: manifestObj, options: [.prettyPrinted, .sortedKeys])
            try data.write(to: hostManifestURL, options: .atomic)
            try writeBridgeState(enabled: store.enabled, presetId: store.activePreset.id)
            return .success("Firefox Native Messaging host registered. CirroPane will keep bridge state synced locally.")
        } catch {
            return .failure(error)
        }
    }

    static func removeHostManifest() -> Result<String, Error> {
        let fm = FileManager.default
        do {
            if fm.fileExists(atPath: hostManifestURL.path) {
                try fm.removeItem(at: hostManifestURL)
            }
            if fm.fileExists(atPath: stateFileURL.path) {
                try fm.removeItem(at: stateFileURL)
            }
            return .success("Firefox Sync Bridge disabled and Native Messaging manifest removed cleanly.")
        } catch {
            return .failure(error)
        }
    }

    static func writeBridgeState(enabled: Bool, presetId: String) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: stateFileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let payload: [String: Any] = [
            "enabled": enabled,
            "presetId": presetId,
            "updatedAt": ISO8601DateFormatter().string(from: Date()),
            "source": "macos-bridge",
        ]
        let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: stateFileURL, options: .atomic)
    }
}
