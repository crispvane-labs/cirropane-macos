import SwiftUI

struct MonochromePalette {
    let colorScheme: ColorScheme

    var background: Color { colorScheme == .dark ? .black : .white }
    var foreground: Color { colorScheme == .dark ? .white : .black }
    var border: Color { colorScheme == .dark ? .white : .black }

    var buttonDefaultBackground: Color { colorScheme == .dark ? .white : .black }
    var buttonDefaultForeground: Color { colorScheme == .dark ? .black : .white }
    var buttonSelectedBackground: Color { colorScheme == .dark ? .black : .white }
    var buttonSelectedForeground: Color { colorScheme == .dark ? .white : .black }
}

func tickPrefixed(_ title: String, isSelected: Bool) -> String {
    let clean = title.hasPrefix("✓ ") ? String(title.dropFirst(2)) : title
    return isSelected ? "✓ \(clean)" : clean
}

struct MonochromeButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    let isSelected: Bool
    let fillWidth: Bool

    init(isSelected: Bool = false, fillWidth: Bool = false) {
        self.isSelected = isSelected
        self.fillWidth = fillWidth
    }

    func makeBody(configuration: Configuration) -> some View {
        let palette = MonochromePalette(colorScheme: colorScheme)
        let activeVisual = isSelected || configuration.isPressed

        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(activeVisual ? palette.buttonSelectedForeground : palette.buttonDefaultForeground)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: fillWidth ? .infinity : nil, minHeight: 44, alignment: fillWidth ? .leading : .center)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(activeVisual ? palette.buttonSelectedBackground : palette.buttonDefaultBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(palette.border, lineWidth: 2)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
