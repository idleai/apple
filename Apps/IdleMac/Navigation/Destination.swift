import SwiftUI

enum Navigator: String, CaseIterable {
    case files = "Files"
    case spec = "Spec"
    case activity = "Activity"
    case views = "Views"
    var icon: String {
        switch self {
        case .files: "folder"
        case .spec: "book"
        case .activity: "clock.arrow.circlepath"
        case .views: "rectangle.split.2x1"
        }
    }
}
enum Page: Equatable {
    case overview, editor, activity, conversation, board, control, settings, file
}
enum Panel: String, Identifiable {
    case providers, newSession, switcher, goal, review, preview, field, screen
    var id: String { rawValue }
}
