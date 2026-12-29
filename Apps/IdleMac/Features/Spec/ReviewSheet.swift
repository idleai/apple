import IdleKit
import SwiftUI

struct CheckMessage: View {
    @EnvironmentObject var w: Workspace
    var body: some View {
        if w.runningCheck {
            ProgressView("Checking spec…").controlSize(.small)
        } else if let check = w.check {
            ScrollView { Text(check).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }
                .frame(maxHeight: 70)
        }
    }
}

struct ReviewSheet: View {
    @EnvironmentObject var w: Workspace
    @State private var confirm = false
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Review changes").font(.title.bold())
            if let change = w.review.first {
                Text(change.path).foregroundStyle(.secondary)
                HSplitView {
                    CodeDocument(name: "On disk", text: w.selected?.source ?? "")
                    CodeDocument(name: "Proposed", text: change.text)
                }
                if w.selected?.protected == true {
                    Toggle("I reviewed the locked declarations in this file", isOn: $confirm)
                }
                CheckMessage()
                HStack {
                    Button("Back") { w.panel = nil }.keyboardShortcut(.cancelAction)
                    Spacer()
                    Button("Validate") { w.validate(changes: w.review) }
                    Button("Save changes") { w.validate(save: true, changes: w.review) }.keyboardShortcut(
                        .defaultAction
                    )
                    .disabled(w.runningCheck || (w.selected?.protected == true && !confirm))
                }
            }
        }.padding(20).frame(minWidth: 680, idealWidth: 940, minHeight: 440, idealHeight: 610)
            .onAppear { w.check = nil }.interactiveDismissDisabled(w.runningCheck)
    }
}
