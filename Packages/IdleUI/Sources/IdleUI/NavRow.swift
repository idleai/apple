import SwiftUI

public struct NavRow: View {
    let label, icon: String
    let active: Bool
    let count: String
    let action: () -> Void
    public init(
        _ label: String, _ icon: String, active: Bool = false, count: String = "", action: @escaping () -> Void
    ) {
        self.label = label
        self.icon = icon
        self.active = active
        self.count = count
        self.action = action
    }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: icon).frame(width: 18).foregroundStyle(
                    active ? Color.accentColor : Color.secondary)
                Text(label).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
                if !count.isEmpty { Text(count).font(.caption).foregroundStyle(.secondary) }
            }.padding(.horizontal, 8).frame(height: 29)
                .background(
                    active ? Color.accentColor.opacity(0.17) : .clear, in: RoundedRectangle(cornerRadius: 7)
                )
                .contentShape(Rectangle())
        }.buttonStyle(.plain).help(label).accessibilityAddTraits(active ? .isSelected : [])
    }
}
