import Combine
import SwiftUI

@main
struct IdleApp: App {
    @StateObject private var window = Workspace()
    @StateObject private var pilot = PilotSession.live()
    var body: some Scene {
        Window("Idle", id: "idle") {
            Shell().environmentObject(window).environmentObject(pilot)
                .sheet(isPresented: $pilot.showingAccount) { WorkspaceAccount(pilot: pilot, window: window) }
                .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
                    .receive(on: RunLoop.main)) { _ in
                    pilot.recheck(config: .managed, at: Date())
                }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    pilot.recheck(config: .managed, at: Date())
                }
                .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name.NSSystemClockDidChange)) { _ in
                    pilot.recheck(config: .managed, at: Date())
                }
                .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)) { _ in
                    pilot.recheck(config: .managed, at: Date())
                }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                    pilot.signOut()
                }
                .frame(minWidth: 680, minHeight: 510)
                .onAppear {
                    // Hosted tests must never reopen the user’s recent workspace.
                    guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
                    NSApp.activate(ignoringOtherApps: true)
                    window.start()
                }
                .onDisappear { window.closeWindow() }
                .onOpenURL { url in if url.isFileURL { window.open(url) } }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1280, height: 760)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Session…") { window.newSession() }.keyboardShortcut("n")
                Button("Open Folder…") { window.choose() }.keyboardShortcut("o")
                Button("Open Spec…") { window.chooseSpec() }.keyboardShortcut("o", modifiers: [.command, .shift])
                Button("Start with a Goal…") { window.choose(goal: true) }.keyboardShortcut(
                    "n", modifiers: [.command, .shift])
            }
            CommandGroup(replacing: .saveItem) {
                Button("Review Changes…") { window.showReview() }.keyboardShortcut("s").disabled(
                    window.page != .editor || window.edits[window.selectedDoc] == nil)
                Button("Check Spec") { window.validate() }.keyboardShortcut("b").disabled(window.checkout == nil)
            }
            CommandGroup(replacing: .appSettings) {
                Button("Workspace Settings…") {
                    window.welcome = false
                    window.navigate(.settings)
                }.keyboardShortcut(",").disabled(window.checkout == nil)
                if pilot.phase != .local {
                    Button("Workspace Account…") { pilot.showingAccount = true }
                        .disabled(window.panel != nil)
                }
                Button("Show Welcome") {
                    window.welcome = true
                    window.tour = false
                }
            }
            CommandMenu("Navigate") {
                Button("Go Back") { window.back() }.keyboardShortcut("[").disabled(!window.canGoBack)
                Button("Find in Activity") {
                    window.navigator = .activity
                    window.welcome = false
                    if window.page != .activity { window.navigate(.activity) }
                    window.showFind = true
                }.keyboardShortcut("f").disabled(window.checkout == nil)
                Button("Refresh") {
                    window.scan()
                    window.refresh()
                }.keyboardShortcut("r")
                Button("Toggle Navigator") { window.rail.toggle() }.keyboardShortcut("0")
                Button("Toggle Inspector") { window.inspector.toggle() }.keyboardShortcut(
                    "0", modifiers: [.command, .option])
            }
        }
    }
}
