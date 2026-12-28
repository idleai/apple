import IdleKit
import SwiftUI

struct NewSessionSheet: View {
    @EnvironmentObject var w: Workspace
    @State private var title = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New Session").font(.title.bold())
            Text("\(w.fileTitle)   /   \(w.checkout?.branch ?? "")").foregroundStyle(.secondary)
            TextField("Session name", text: $title).textFieldStyle(.roundedBorder)
            LabeledContent("Host", value: "This Mac")
            LabeledContent("Provider", value: w.provider?.label ?? "Set up before sending")
            if let id = w.newParent, let parent = w.sessions.first(where: { $0.session.id == id }) {
                LabeledContent("Linked to", value: parent.session.title)
            }
            Divider()
            Text("Create an empty conversation. No prompt or file is sent until you choose Send.").foregroundStyle(
                .secondary)
            if let error = w.notice { Text(error).foregroundStyle(.orange) }
            HStack {
                Button("Cancel") { w.panel = nil }.keyboardShortcut(.cancelAction)
                Spacer()
                Button("Create") { w.create(title.trimmingCharacters(in: .whitespacesAndNewlines)) }
                    .keyboardShortcut(.defaultAction).disabled(
                        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || w.busy)
            }
        }.padding(24).frame(width: 430).interactiveDismissDisabled(w.busy)
    }
}
