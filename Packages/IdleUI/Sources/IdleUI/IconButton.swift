import SwiftUI

public struct IconButton: View {
    let icon, title: String
    var on = false
    var action: () -> Void
    public init(_ icon: String, _ title: String, on: Bool = false, action: @escaping () -> Void) {
        self.icon = icon
        self.title = title
        self.on = on
        self.action = action
    }
    public var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 14, weight: .medium)).frame(width: 30, height: 28)
                .foregroundStyle(on ? Color.accentColor : Color.secondary)
                .background(
                    on ? Color.accentColor.opacity(0.13) : Color.clear, in: RoundedRectangle(cornerRadius: 7)
                )
                .contentShape(Rectangle())
        }.buttonStyle(.plain).help(title).accessibilityLabel(title)
    }
}
