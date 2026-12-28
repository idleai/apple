import IdleKit
import SwiftUI

extension String {
    var heading: String {
        let words = replacingOccurrences(of: "-", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }
}

struct SpecOverview: View {
    @EnvironmentObject var w: Workspace
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Label("Spec overview", systemImage: "book").font(.title.bold())
                    Spacer()
                    Button("Open Spec…") { w.chooseSpec() }
                    Button("Rescan") { w.scan() }
                    Button("Check spec") { w.validate() }.disabled(w.docs.isEmpty || w.runningCheck)
                }
                Text(w.folder?.path ?? "").foregroundStyle(.secondary).textSelection(.enabled)
                if w.runningCheck { ProgressView().controlSize(.small) }
                if let message = w.check {
                    Text(message).font(.system(.callout, design: .monospaced)).textSelection(.enabled)
                }
                if w.docs.isEmpty {
                    ContentUnavailableView {
                        Label("No spec in this folder", systemImage: "doc.text.magnifyingglass")
                    } description: {
                        Text("Start with an outcome or open a folder with a product or workspace spec.")
                    } actions: {
                        Button("Start with a goal") { w.panel = .goal }.buttonStyle(.borderedProminent)
                        Button("Open Folder…") { w.choose() }
                    }
                }
                if !w.edits.isEmpty {
                    Text("Unsaved changes").font(.headline)
                    ForEach(w.edits.values.sorted { $0.path < $1.path }) { change in
                        Button(change.path) { w.edit(change.path) }.buttonStyle(.link)
                    }
                }
                ForEach(w.docs) { doc in
                    Button {
                        w.edit(doc.id)
                    } label: {
                        HStack(alignment: .top, spacing: 14) {
                            Image(
                                systemName: doc.issue != nil
                                    ? "exclamationmark.triangle"
                                    : doc.format == "workspace" ? "square.grid.2x2" : "doc.text"
                            )
                            .font(.title2).foregroundStyle(doc.issue == nil ? Color.accentColor : Color.orange)
                            VStack(alignment: .leading, spacing: 5) {
                                Text(doc.name).font(.headline)
                                Text(doc.path).font(.caption).foregroundStyle(.secondary)
                                if let issue = doc.issue {
                                    Text(issue).foregroundStyle(.orange)
                                } else if !doc.purpose.isEmpty {
                                    Text(doc.purpose).lineSpacing(3).foregroundStyle(.secondary).fixedSize(
                                        horizontal: false, vertical: true)
                                }
                            }
                            Spacer()
                            Text(doc.flows.isEmpty ? doc.format : "\(doc.flows.count) flows").foregroundStyle(
                                .secondary)
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                        }.padding(16).background(Color.tintFill, in: RoundedRectangle(cornerRadius: 11))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }.padding(28).frame(maxWidth: 880, alignment: .leading).frame(maxWidth: .infinity)
        }
    }
}

struct SpecEditor: View {
    @EnvironmentObject var w: Workspace
    var body: some View {
        if let saved = w.selected {
            let doc = w.rendered ?? saved
            VStack(spacing: 0) {
                HStack {
                    if !w.flowID.isEmpty {
                        Button(doc.name) { w.edit(doc.id) }.buttonStyle(.link)
                        Image(systemName: "chevron.right").font(.caption2)
                        Text(w.flow?.feature.heading ?? "").lineLimit(1)
                    } else {
                        Text(doc.path).font(.headline).lineLimit(1)
                    }
                    Spacer()
                    Picker("Mode", selection: $w.yaml) {
                        Text("Editor").tag(false)
                        Text("YAML").tag(true)
                    }
                    .labelsHidden().pickerStyle(.segmented).fixedSize()
                    Button("Review") { w.showReview() }.disabled(w.edits[doc.id] == nil)
                }.padding(.horizontal, 16).frame(height: 45)
                Divider()
                if w.yaml {
                    if let change = w.edits[doc.id], change.base != saved.source {
                        Text("This draft is based on an older file. Review the disk version before saving.")
                            .foregroundStyle(.orange).padding(8)
                    }
                    TextEditor(
                        text: Binding(
                            get: { w.edits[doc.id]?.text ?? doc.source }, set: { w.changeSource($0, for: saved) })
                    )
                    .font(.system(size: 13, design: .monospaced)).scrollContentBackground(.hidden).padding(12).id(
                        doc.id)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 14) {
                            if let flow = w.flow {
                                HStack {
                                    Text(flow.id.heading).font(.title.bold())
                                    Spacer()
                                    if flow.locked { Image(systemName: "lock") }
                                }
                                Text(doc.path).font(.caption).foregroundStyle(.secondary)
                                HStack {
                                    Text("Story  ·  \(flow.role)").font(.subheadline.weight(.semibold))
                                    Spacer()
                                    Button("Edit story") {
                                        w.beginField(
                                            "story", ["features", flow.feature, "flows", flow.id, "story"])
                                    }.buttonStyle(.link)
                                }
                                Text(flow.story).textSelection(.enabled).frame(
                                    maxWidth: .infinity, alignment: .leading
                                )
                                .padding(12).background(Color.tintFill, in: RoundedRectangle(cornerRadius: 8))
                                Routes(doc: doc, flow: flow)
                                stepList("Steps", flow.steps)
                                stepList("Checks", flow.checks)
                                stepList("Actions", flow.actions)
                            } else {
                                HStack {
                                    Text(doc.name).font(.title.bold())
                                    if !doc.version.isEmpty { Text(doc.version).foregroundStyle(.secondary) }
                                    Spacer()
                                    if !doc.purpose.isEmpty {
                                        Button("Edit purpose") {
                                            w.beginField(
                                                "purpose",
                                                doc.format == "product" ? ["product", "purpose"] : ["purpose"])
                                        }.buttonStyle(.link)
                                    }
                                }
                                if let issue = doc.issue { Text(issue).foregroundStyle(.orange) }
                                if !doc.purpose.isEmpty {
                                    Text(doc.purpose).lineSpacing(4).textSelection(.enabled)
                                }
                                members("Products", doc.products, doc)
                                members("Modules", doc.modules, doc)
                                members("Platforms", doc.platforms, doc)
                                if !doc.roles.isEmpty {
                                    Text("Roles").font(.headline)
                                    ForEach(doc.roles.keys.sorted(), id: \.self) { role in
                                        HStack {
                                            Text(role).bold()
                                            Text(doc.roles[role] ?? "").foregroundStyle(.secondary)
                                            Spacer()
                                            Button("Edit") { w.beginField(role, ["product", "roles", role]) }
                                                .buttonStyle(.link)
                                        }
                                    }
                                }
                                ForEach(
                                    Array(Set(doc.flows.map(\.feature)).union(doc.goals.keys)).sorted(), id: \.self
                                ) { feature in
                                    let flows = doc.flows.filter { $0.feature == feature }
                                    Text(feature.heading).font(.title3.bold()).padding(.top, 10)
                                    HStack {
                                        Text(doc.goals[feature] ?? "").foregroundStyle(.secondary).textSelection(
                                            .enabled)
                                        Spacer()
                                        if doc.goals[feature] != nil {
                                            Button("Edit goal") {
                                                w.beginField("goal", ["features", feature, "goal"])
                                            }.buttonStyle(.link)
                                        }
                                    }
                                    ForEach(flows) { f in
                                        Button {
                                            w.edit(doc.id, flow: f.id)
                                        } label: {
                                            HStack(spacing: 12) {
                                                Image(
                                                    systemName: f.locked
                                                        ? "lock" : "point.3.connected.trianglepath.dotted"
                                                ).foregroundStyle(.blue)
                                                VStack(alignment: .leading, spacing: 4) {
                                                    Text(f.id.heading).font(.headline)
                                                    Text(f.story).foregroundStyle(.secondary).lineLimit(3)
                                                }
                                                Spacer()
                                                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                                            }.padding(12).background(
                                                Color.tintFill, in: RoundedRectangle(cornerRadius: 8))
                                        }.buttonStyle(.plain)
                                    }
                                }
                                stepList("Screens", doc.screens)
                            }
                        }.padding(24).frame(maxWidth: 920, alignment: .leading).frame(maxWidth: .infinity)
                    }.id(doc.id + w.flowID)
                }
                Divider()
                HStack {
                    Label(doc.path, systemImage: "doc.text").lineLimit(1)
                    Spacer()
                    if w.edits[doc.id] != nil {
                        Text("Edited")
                        Button("Discard draft") {
                            w.edits[doc.id] = nil
                            w.write(w.edits, to: w.checkout?.directory.appendingPathComponent("edits.json"))
                        }
                    }
                    Button("Check spec") { w.validate(changes: w.edits[doc.id].map { [$0] } ?? []) }.disabled(
                        w.runningCheck)
                }.font(.caption).foregroundStyle(.secondary).padding(9)
                if let check = w.check {
                    HStack {
                        ScrollView {
                            Text(check).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                        }.frame(maxHeight: 68)
                        IconButton("xmark", "Dismiss") { w.check = nil }
                    }.padding(8).background(.bar)
                }
            }
        } else {
            SpecOverview()
        }
    }

    @ViewBuilder func members(_ label: String, _ members: [String: String], _ doc: SpecFile) -> some View {
        if !members.isEmpty {
            Text(label).font(.title3.bold())
            ForEach(members.keys.sorted(), id: \.self) { key in
                let member = members[key] ?? ""
                Button {
                    let prefix = doc.path.split(separator: "/").dropLast().map(String.init)
                    w.edit((prefix + [member]).joined(separator: "/"))
                } label: {
                    HStack {
                        Label(key, systemImage: "doc.text")
                        Spacer()
                        Text(member).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12).frame(height: 38).background(
                        Color.tintFill, in: RoundedRectangle(cornerRadius: 7))
                }.buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder func stepList(_ title: String, _ steps: [Step]) -> some View {
        if !steps.isEmpty {
            HStack {
                Text(title).font(.title3.bold())
                Text(String(steps.count)).foregroundStyle(.secondary)
            }.padding(.top, 10)
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: 12) {
                    if title == "Steps" {
                        Text("\(index+1)").font(.caption.bold()).frame(width: 25, height: 25).background(
                            .blue.opacity(0.16), in: Circle())
                    } else {
                        Image(systemName: title == "Checks" ? "checkmark.circle" : "square.stack").foregroundStyle(
                            .blue
                        ).padding(.top, 2)
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        Text(step.text).font(.body.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                        HStack {
                            Text(step.id).font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
                            if !step.reference.isEmpty {
                                Button(step.reference) { w.follow(step) }.buttonStyle(.link)
                            }
                        }
                    }
                    Spacer()
                    if title == "Screens", let doc = w.rendered {
                        Button("Inspect") { w.showScreen(step.id, in: doc) }
                    } else if let flow = w.flow, title == "Steps" || title == "Checks",
                        step.field != nil || step.reference.isEmpty
                    {
                        IconButton("pencil", "Edit " + step.id) {
                            let path = ["features", flow.feature, "flows", flow.id]
                            let part = title == "Steps" ? ["steps", String(index), step.id] : ["checks", step.id]
                            w.beginField(step.id, path + part + (step.field.map { [$0] } ?? []))
                        }
                    }
                }.padding(12).background(
                    w.selectedStep == step ? Color.accentColor.opacity(0.18) : Color.tintFill,
                    in: RoundedRectangle(cornerRadius: 7)
                )
                .contentShape(Rectangle()).onTapGesture {
                    w.selectedStep = step
                    w.inspector = true
                }
            }
        }
    }
}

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

struct CodeDocument: View {
    let name, text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).font(.headline).padding(12).lineLimit(1).truncationMode(.middle)
            Divider()
            ScrollView([.horizontal, .vertical]) {
                Text(verbatim: text).font(.system(size: 12, design: .monospaced)).textSelection(.enabled)
                    .fixedSize().padding(14)
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(Color.surface)
        }.frame(minWidth: 220)
    }
}

struct PreviewSheet: View {
    @EnvironmentObject var w: Workspace
    @State private var index = 0
    var body: some View {
        VStack {
            HStack {
                if w.preview.count > 1 {
                    Picker("Document", selection: $index) {
                        ForEach(w.preview.indices, id: \.self) { i in Text(w.preview[i].name).tag(i) }
                    }.pickerStyle(.segmented)
                }
                Spacer()
                Button("Done") { w.panel = nil }.keyboardShortcut(.cancelAction)
            }
            if w.preview.indices.contains(index) {
                CodeDocument(name: w.preview[index].name, text: w.preview[index].text)
            }
        }.padding(16).frame(minWidth: 610, idealWidth: 910, minHeight: 430, idealHeight: 630)
    }
}
