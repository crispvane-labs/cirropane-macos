import Foundation

/// Minimal zero-PII Firefox Native Messaging host helper for CirroPane for macOS.
/// Reads a 4-byte little-endian length-prefixed JSON request from stdin and replies with
/// the latest local bridge state snapshot from ~/Library/Application Support/CirroPane/firefox-bridge-state.json.

func readNativeMessage() -> Data? {
    let stdin = FileHandle.standardInput
    guard let header = try? stdin.read(upToCount: 4), header.count == 4 else {
        return nil
    }
    let length = header.withUnsafeBytes { ptr -> UInt32 in
        ptr.load(as: UInt32.self).littleEndian
    }
    guard length > 0, length <= 65_536 else {
        return nil
    }
    return try? stdin.read(upToCount: Int(length))
}

func writeNativeMessage(_ payload: Data) {
    var len = UInt32(payload.count).littleEndian
    let header = withUnsafeBytes(of: &len) { Data($0) }
    let stdout = FileHandle.standardOutput
    try? stdout.write(contentsOf: header)
    try? stdout.write(contentsOf: payload)
}

func loadBridgeStatePayload() -> Data {
    let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
    if let stateURL = appSupport?.appendingPathComponent("CirroPane/firefox-bridge-state.json"),
       let data = try? Data(contentsOf: stateURL),
       !data.isEmpty {
        return data
    }
    let fallback: [String: Any] = [
        "enabled": false,
        "presetId": "clear-day",
        "source": "macos-bridge",
    ]
    return (try? JSONSerialization.data(withJSONObject: fallback)) ?? Data("{\"enabled\":false}".utf8)
}

if readNativeMessage() != nil {
    writeNativeMessage(loadBridgeStatePayload())
}
