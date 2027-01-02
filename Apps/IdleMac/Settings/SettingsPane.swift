import IdleKit
import SwiftUI

struct SettingsPane: View {
    @EnvironmentObject var w: Workspace
    @EnvironmentObject var pilot: PilotSession
    var body: some View {
        Form {
            Section("Workspace") {
                LabeledContent("Folder", value: w.folder?.path ?? "")
                LabeledContent("Branch", value: w.checkout?.branch ?? "")
                if pilot.phase == .local {
                    LabeledContent("Member", value: NSFullUserName())
                } else {
                    LabeledContent("Mac user", value: NSFullUserName())
                    Button("Workspace Account…") { pilot.showingAccount = true }
                }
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
