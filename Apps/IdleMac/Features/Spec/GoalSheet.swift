import IdleKit
import SwiftUI

struct GoalSheet: View {
    @EnvironmentObject var w: Workspace
    @State private var goal = Goal()
    @State private var message = ""
    @State private var preview = [SpecChange]()
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text(preview.isEmpty ? "Start with a goal" : "Review the first spec").font(.title.bold())
            if preview.isEmpty {
                Text("Describe one outcome and how you’ll know it works.").foregroundStyle(.secondary)
                HStack {
                    field("Product name", $goal.name, "Product")
                    VStack(alignment: .leading) {
                        Text("Structure").font(.headline)
                        Picker("Structure", selection: $goal.workspace) {
                            Text("Standalone product").tag(false)
                            Text("Workspace + product").tag(true)
                        }.labelsHidden()
                    }
                }
                field("Long-term objective", $goal.purpose, "What are you building?")
                field("First actor", $goal.role, "member")
                field("First story", $goal.story, "What should someone be able to do?")
                field("Expected result", $goal.result, "How will they know it worked?")
                Label("No agent or provider is needed.", systemImage: "lock").foregroundStyle(.secondary)
            } else {
                ForEach($preview) { $file in
                    Text(file.path).font(.headline)
                    TextEditor(text: $file.text).font(.system(.body, design: .monospaced)).frame(
                        minHeight: 90, maxHeight: file.path.contains("workspace.yaml") ? 95 : 260)
                }
            }
            if !message.isEmpty { Text(message).foregroundStyle(.orange) }
            CheckMessage()
            HStack {
                Button("Cancel") { w.panel = nil }.keyboardShortcut(.cancelAction)
                Spacer()
                if preview.isEmpty {
                    Button("Preview spec") {
                        do {
                            preview = try goal.preview()
                            w.validate(changes: preview)
                        } catch { message = error.localizedDescription }
                    }.disabled(!goal.complete).keyboardShortcut(.defaultAction)
                } else {
                    Button("Back") {
                        preview = []
                        w.check = nil
                    }
                    Button("Create spec") { w.validate(save: true, changes: preview) }.disabled(w.runningCheck)
                        .keyboardShortcut(.defaultAction)
                }
            }
        }.padding(24).frame(width: 580).onAppear { w.check = nil }.interactiveDismissDisabled(w.runningCheck)
    }
    func field(_ label: String, _ value: Binding<String>, _ prompt: String) -> some View {
        VStack(alignment: .leading) {
            Text(label).font(.headline)
            TextField(prompt, text: value, axis: .vertical).lineLimit(1...4).textFieldStyle(.roundedBorder)
        }
    }
}
