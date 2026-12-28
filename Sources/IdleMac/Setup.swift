import AppTypes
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

struct ProviderSheet: View {
    @EnvironmentObject var w: Workspace
    @State private var config = Provider()
    @State private var tested: Provider?
    @State private var testing = false
    @State private var message = ""
    @State private var task: Task<Void, Never>?
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Providers").font(.title.bold())
            Text(w.folder?.path ?? "Open a workspace to save a folder default.").font(.callout).foregroundStyle(
                .secondary)
            Picker("Connection", selection: $config.profile) {
                Text("Local model · OpenAI-compatible").tag("")
                Divider()
                ForEach(AgentProfile.all) { option in
                    Text(option.name + (option.installed != nil ? "  ·  Found" : "  ·  Locate executable")).tag(
                        option.id)
                }
            }.onChange(of: config.profile) { _, profile in
                if profile != w.provider?.profile || config.executable.isEmpty {
                    config.executable = config.agent?.installed ?? ""
                }
            }
            if let agent = config.agent {
                HStack {
                    TextField("Absolute path to \(agent.command)", text: $config.executable).textFieldStyle(
                        .roundedBorder)
                    Button("Locate…") {
                        let panel = NSOpenPanel()
                        panel.canChooseFiles = true
                        panel.canChooseDirectories = false
                        if panel.runModal() == .OK, let url = panel.url { config.executable = url.path }
                    }
                }
                Text(([agent.command] + agent.flags).joined(separator: " ")).font(
                    .system(.callout, design: .monospaced))
                Text(
                    "This runs the chosen ACP executable with your Mac account. Sending gives the agent the workspace folder and its own configured tools. Idle declines requests for additional permissions."
                ).foregroundStyle(.secondary)
            } else {
                HStack {
                    Text("127.0.0.1")
                    TextField("Port", text: $config.port).frame(width: 80)
                    TextField("Model ID", text: $config.model)
                }.textFieldStyle(.roundedBorder)
                Text("Send the conversation to this local chat endpoint. Files and tools stay off.")
                    .foregroundStyle(.secondary)
            }
            Divider()
            Text(
                "Test sends “Reply with the word Ready.” in a temporary folder without your project files. The provider may charge for this request."
            ).font(.callout)
            HStack {
                Button("Test connection") {
                    testing = true
                    message = ""
                    tested = nil
                    let candidate = config
                    task = Task {
                        defer { testing = false }
                        do {
                            let result = try await candidate.test()
                            try Task.checkCancellation()
                            tested = candidate
                            message = "Connected · " + String(result.prefix(120))
                        } catch { message = error.localizedDescription }
                    }
                }.disabled(!config.valid || testing)
                if testing { ProgressView().controlSize(.small) }
                Text(message).lineLimit(4).foregroundStyle(tested == config ? Color.green : Color.secondary)
            }
            HStack {
                Button("Cancel") { w.panel = nil }.keyboardShortcut(.cancelAction)
                if w.provider != nil { Button("Disconnect") { w.configure(nil) }.disabled(w.hasRunning) }
                Spacer()
                Button("Use for this folder") { w.configure(config) }.buttonStyle(.borderedProminent)
                    .disabled(tested != config || w.checkout == nil || w.hasRunning || testing)
            }
        }.padding(24).frame(width: 530).onAppear { config = w.provider ?? Provider() }.onDisappear {
            task?.cancel()
        }
    }
}

struct Switcher: View {
    @EnvironmentObject var w: Workspace
    @State private var search = ""
    @State private var selection: String?
    var paths: [String] {
        Array(NSOrderedSet(array: w.worktrees + w.recent)).compactMap { $0 as? String }.filter {
            search.isEmpty || $0.localizedCaseInsensitiveContains(search)
                || w.branches[$0]?.localizedCaseInsensitiveContains(search) == true
        }
    }
    func move(_ delta: Int) {
        let results = paths
        guard !results.isEmpty else {
            selection = nil
            return
        }
        let i = selection.flatMap { results.firstIndex(of: $0) } ?? (delta > 0 ? -1 : results.count)
        selection = results[min(results.count - 1, max(0, i + delta))]
    }
    func openSelection() {
        guard let selection, paths.contains(selection), !w.busy else { return }
        w.open(URL(fileURLWithPath: selection))
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Workspaces and worktrees").font(.title2.bold())
            TextField("Filter by branch, name or path", text: $search).textFieldStyle(.roundedBorder)
                .onChange(of: search) { _, _ in selection = paths.first }
                .onSubmit { openSelection() }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 3) {
                        if paths.isEmpty {
                            Text("No matching folders or branches").foregroundStyle(.secondary).padding()
                        }
                        ForEach(paths, id: \.self) { path in
                            Button {
                                selection = path
                            } label: {
                                HStack {
                                    Image(
                                        systemName: w.worktrees.contains(path) ? "arrow.triangle.branch" : "folder"
                                    )
                                    VStack(alignment: .leading, spacing: 3) {
                                        if let branch = w.branches[path] { Text(branch).font(.headline) }
                                        Text(path).lineLimit(1).truncationMode(.middle)
                                    }
                                    Spacer()
                                    if path == w.folder?.path { Image(systemName: "checkmark") }
                                }.padding(8).contentShape(Rectangle())
                                    .background(
                                        selection == path ? Color.accentColor.opacity(0.20) : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 7))
                            }.buttonStyle(.plain).accessibilityLabel(path)
                                .accessibilityAddTraits(selection == path ? .isSelected : [])
                                .simultaneousGesture(
                                    TapGesture(count: 2).onEnded {
                                        selection = path
                                        openSelection()
                                    }
                                ).id(path)
                        }
                    }.padding(4)
                }.onChange(of: selection) { _, item in if let item { proxy.scrollTo(item) } }
            }.frame(height: 230)
            HStack {
                Button("Open Folder…") {
                    w.panel = nil
                    DispatchQueue.main.async { w.choose() }
                }
                Spacer()
                Button("Cancel") { w.panel = nil }.keyboardShortcut(.cancelAction)
                Button("Open") { openSelection() }.keyboardShortcut(.defaultAction)
                    .disabled(selection == nil || !paths.contains(selection ?? ""))
            }
        }.padding(22).frame(width: 560)
            .onKeyPress(.downArrow) {
                move(1)
                return .handled
            }
            .onKeyPress(.upArrow) {
                move(-1)
                return .handled
            }
    }
}

struct SettingsPane: View {
    @EnvironmentObject var w: Workspace
    var body: some View {
        Form {
            Section("Workspace") {
                LabeledContent("Folder", value: w.folder?.path ?? "")
                LabeledContent("Branch", value: w.checkout?.branch ?? "")
                LabeledContent("Member", value: NSFullUserName())
                Button("Change workspace…") { w.panel = .switcher }
                Button("Show Welcome") {
                    w.welcome = true
                    w.tour = false
                }
                if w.files.contains("AGENTS.md") { Button("Read AGENTS.md") { w.openFile("AGENTS.md") } }
            }
            Section("Execution") {
                LabeledContent("Provider", value: w.provider?.label ?? "Not configured")
                Button("Providers…") { w.panel = .providers }
                Button("Watchdog") { w.navigate(.control) }
            }
            Section("Local history") {
                Text(
                    "Sessions, drafts and checkout settings stay in your Mac account. The Activity index also reads Git and retained EditChain records."
                )
                if let path = w.checkout?.directory {
                    if FileManager.default.fileExists(atPath: path.appendingPathComponent("retained").path) {
                        Label("One EditChain snapshot attached", systemImage: "archivebox")
                    } else {
                        Button("Import EditChain snapshot…") { w.importArchive() }.disabled(w.hasRunning || w.busy)
                    }
                    Button("Show in Finder") { NSWorkspace.shared.open(path) }
                }
            }
        }.formStyle(.grouped)
    }
}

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

struct WorkBoard: View {
    @EnvironmentObject var w: Workspace
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(w.issuesOnly ? "Open failures" : "Delivery board").font(.title.bold())
            Text("Recorded turns by outcome").foregroundStyle(.secondary)
            ScrollView {
                HStack(alignment: .top) {
                    ForEach(
                        w.issuesOnly ? ["Failed"] : ["Pending", "Failed", "Succeeded", "Cancelled"], id: \.self
                    ) { status in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(status).font(.headline)
                            let prompts = w.sessions.flatMap { w.prompts($0.session.id) }.filter {
                                (w.answer($0)?.status ?? "Pending") == status
                            }
                            if prompts.isEmpty { Text("No turns").foregroundStyle(.secondary) }
                            ForEach(prompts, id: \.input) { p in
                                Button {
                                    w.select(p.input.sessionId)
                                } label: {
                                    Text(p.text ?? "Recorded turn").lineLimit(5)
                                        .frame(maxWidth: .infinity, alignment: .leading).padding(12).background(
                                            Color.tintFill, in: RoundedRectangle(cornerRadius: 8))
                                }.buttonStyle(.plain)
                            }
                        }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(
                            Color.tintFill, in: RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
        }.padding(20)
    }
}
