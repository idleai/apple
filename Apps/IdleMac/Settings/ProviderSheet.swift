import IdleKit
import SwiftUI

struct ProviderSheet: View {
    @EnvironmentObject var w: Workspace
    @State private var config = Provider()
    @State private var origin: Workspace.Request?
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
                    guard let origin, w.accepts(origin) else { return }
                    testing = true
                    message = ""
                    tested = nil
                    let candidate = config
                    task = Task {
                        defer { testing = false }
                        do {
                            let result = try await candidate.test()
                            guard !Task.isCancelled, candidate == config, w.accepts(origin) else { return }
                            tested = candidate
                            message = "Connected · " + String(result.prefix(120))
                        } catch {
                            guard !Task.isCancelled, candidate == config, w.accepts(origin) else { return }
                            message = error.localizedDescription
                        }
                    }
                }.disabled(!config.valid || testing)
                if testing { ProgressView().controlSize(.small) }
                Text(message).lineLimit(4).foregroundStyle(tested == config ? Color.green : Color.secondary)
            }
            HStack {
                Button("Cancel") { w.panel = nil }.keyboardShortcut(.cancelAction)
                if w.provider != nil {
                    Button("Disconnect") {
                        if let origin { w.configure(nil, for: origin) }
                    }.disabled(w.hasRunning)
                }
                Spacer()
                Button("Use for this folder") {
                    if let origin { w.configure(config, for: origin) }
                }.buttonStyle(.borderedProminent)
                    .disabled(tested != config || w.checkout == nil || w.hasRunning || testing)
            }
        }.padding(24).frame(width: 530)
            .onAppear {
                origin = w.request
                config = w.provider ?? Provider()
            }
            .onChange(of: config) { _, _ in
                task?.cancel()
                tested = nil
                message = ""
            }
            .onDisappear { task?.cancel() }
    }
}
