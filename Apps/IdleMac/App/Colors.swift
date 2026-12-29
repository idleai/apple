import SwiftUI

extension Color {
    static let surface = Color(nsColor: .controlBackgroundColor)
    static let pane = Color(
        nsColor: NSColor(name: nil) { appearance in
            if appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua {
                return NSColor(srgbRed: 0.118, green: 0.122, blue: 0.138, alpha: 1)
            }
            return .textBackgroundColor
        })
    static let tintFill = Color.primary.opacity(0.048)
}
