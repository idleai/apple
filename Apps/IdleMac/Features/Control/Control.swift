import IdleKit
import SwiftUI

struct Control: View {
    @EnvironmentObject var w: Workspace
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Watchdog", systemImage: "infinity").font(.title.bold())
            Text("Idle · Automatic dispatch is off").font(.headline)
            Text(
                "This host runs manual conversations only. No coordinator has been attached. You can check the current spec and inspect the workspace’s rules here."
            ).foregroundStyle(.secondary)
            Divider()
            LabeledContent("Products", value: String(w.docs.filter { $0.format == "product" }.count))
            LabeledContent("Saved flows", value: String(w.docs.reduce(0) { $0 + $1.flows.count }))
            LabeledContent("Unsaved drafts", value: String(w.edits.count))
            Button("Validate saved spec") { w.validate() }.disabled(w.runningCheck || w.docs.isEmpty)
            CheckMessage()
            if w.files.contains(".idle/workspace/topology.yaml") {
                Button("View capabilities") { w.openFile(".idle/workspace/topology.yaml") }
            }
            if let doc = w.docs.first(where: { $0.name == "metaharness" }) {
                Button("Review Control requirements") { w.edit(doc.path) }
            }
            Spacer()
        }.padding(32).frame(maxWidth: 700, alignment: .leading)
    }
}
