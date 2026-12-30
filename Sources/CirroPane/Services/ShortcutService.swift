import AppKit
import Foundation

enum ShortcutAction: String, CaseIterable, Identifiable, Sendable {
    case refreshWeather
    case restoreWallpaper
    case toggleSettings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .refreshWeather: return "Refresh weather and update static Desktop wallpaper"
        case .restoreWallpaper: return "Restore previous macOS Desktop wallpaper"
        case .toggleSettings: return "Hide or unhide CirroPane Settings window"
        }
    }
}

struct ShortcutBinding: Codable, Equatable, Sendable {
    let key: String
    let command: Bool
    let option: Bool
    let control: Bool
    let shift: Bool

    var displayString: String {
        var parts: [String] = []
        if control { parts.append("⌃") }
        if option { parts.append("⌥") }
        if shift { parts.append("⇧") }
        if command { parts.append("⌘") }
        parts.append(key.uppercased())
        return parts.joined()
    }

    func matches(event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard flags.contains(.command) == command,
              flags.contains(.option) == option,
              flags.contains(.control) == control,
              flags.contains(.shift) == shift else {
            return false
        }
        guard let chars = event.charactersIgnoringModifiers?.lowercased(), !chars.isEmpty else {
            return false
        }
        return chars == key.lowercased()
    }

    static func parse(event: NSEvent) -> Result<ShortcutBinding, ShortcutParseError>? {
        // Escape cancels capture cleanly
        if event.keyCode == 53 {
            return .failure(.cancelled)
        }

        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let cmd = flags.contains(.command)
        let opt = flags.contains(.option)
        let ctrl = flags.contains(.control)
        let shift = flags.contains(.shift)

        guard cmd || opt || ctrl else {
            return .failure(.missingPrimaryModifier)
        }

        guard let chars = event.charactersIgnoringModifiers?.trimmingCharacters(in: .whitespacesAndNewlines),
              chars.count == 1,
              let scalar = chars.unicodeScalars.first,
              CharacterSet.alphanumerics.contains(scalar) else {
            return .failure(.unsupportedKey)
        }

        return .success(ShortcutBinding(
            key: chars.uppercased(),
            command: cmd,
            option: opt,
            control: ctrl,
            shift: shift
        ))
    }
}

enum ShortcutParseError: LocalizedError {
    case cancelled
    case missingPrimaryModifier
    case unsupportedKey

    var errorDescription: String? {
        switch self {
        case .cancelled:
            return "Shortcut capture cancelled."
        case .missingPrimaryModifier:
            return "Include a primary modifier key (⌘ Command, ⌥ Option, or ⌃ Control) with a letter or number."
        case .unsupportedKey:
            return "Use a letter (A–Z) or number (0–9) with your modifier key."
        }
    }
}
