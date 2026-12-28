import IdleKit
import SwiftUI

@main
struct IdleApp: App {
    @StateObject private var window = Workspace()
    var body: some Scene {
        Window("Idle", id: "idle") {
            Shell().environmentObject(window)
                .frame(minWidth: 680, minHeight: 510)
                .onAppear {
                    NSApp.activate(ignoringOtherApps: true)
                    window.start()
                }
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

extension Color {
    static let surface = Color(nsColor: .controlBackgroundColor)
    static let pane = Color(
        nsColor: NSColor(name: nil) { appearance in
            if appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua {
                return NSColor(srgbRed: 0.118, green: 0.122, blue: 0.138, alpha: 1)
            }
            return .textBackgroundColor
        })
    static let tintFill = Color.primary.opacity(0.048)
}

struct IconButton: View {
    let icon, title: String
    var on = false
    var action: () -> Void
    init(_ icon: String, _ title: String, on: Bool = false, action: @escaping () -> Void) {
        self.icon = icon
        self.title = title
        self.on = on
        self.action = action
    }
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 14, weight: .medium)).frame(width: 30, height: 28)
                .foregroundStyle(on ? Color.accentColor : Color.secondary)
                .background(
                    on ? Color.accentColor.opacity(0.13) : Color.clear, in: RoundedRectangle(cornerRadius: 7)
                )
                .contentShape(Rectangle())
        }.buttonStyle(.plain).help(title).accessibilityLabel(title)
    }
}

struct Shell: View {
    @EnvironmentObject var w: Workspace
    @State private var compactRail = false
    @State private var compactInspector = false
    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.width < 900
            let right = geo.size.width < 1080
            VStack(spacing: 0) {
                header(compact, right).frame(height: 56).padding(.leading, 80).padding(.trailing, 13)
                    .background(.bar).overlay { if w.busy { ProgressView().controlSize(.small) } }
                Divider()
                if w.welcome {
                    if w.tour { Tour() } else { Welcome() }
                } else {
                    HStack(spacing: 0) {
                        if !compact && w.rail {
                            Rail().frame(width: 220)
                            Divider()
                        }
                        center.frame(maxWidth: .infinity, maxHeight: .infinity)
                        if !right && w.inspector && supportsInspector {
                            Divider()
                            Inspector().frame(width: 265)
                        }
                    }
                    .overlay(alignment: .leading) {
                        if compact && compactRail {
                            Color.black.opacity(0.22).onTapGesture { compactRail = false }
                            Rail().frame(width: 232).background(.regularMaterial).shadow(radius: 10)
                        }
                    }
                    .overlay(alignment: .trailing) {
                        if right && compactInspector && supportsInspector {
                            Color.black.opacity(0.18).onTapGesture { compactInspector = false }
                            Inspector().frame(width: 280).background(.regularMaterial).shadow(radius: 9)
                        }
                    }
                }
            }
            .onChange(of: w.page) { _, _ in
                compactRail = false
                compactInspector = false
            }
            .onChange(of: w.selectedDoc) { _, _ in compactRail = false }
            .onChange(of: w.selection) { _, _ in compactRail = false }
            .onExitCommand {
                compactRail = false
                compactInspector = false
                w.showFind = false
            }
        }
        .background(Color.pane)
        .ignoresSafeArea(.container, edges: .top)
        .sheet(item: $w.panel) { panel in
            Group {
                switch panel {
                case .newSession: NewSessionSheet()
                case .providers: ProviderSheet()
                case .switcher: Switcher()
                case .goal: GoalSheet()
                case .review: ReviewSheet()
                case .preview: PreviewSheet()
                case .field: if let field = w.field { FieldSheet(field: field) }
                case .screen: if let screen = w.screen { ScreenSheet(screen: screen) }
                }
            }.environmentObject(w)
        }
        .alert("Idle", isPresented: Binding(get: { w.notice != nil }, set: { if !$0 { w.notice = nil } })) {
            Button("OK") { w.notice = nil }
        } message: {
            Text(w.notice ?? "")
        }
    }

    var supportsInspector: Bool { [.activity, .conversation, .editor, .file].contains(w.page) }
    func header(_ compact: Bool, _ right: Bool) -> some View {
        HStack(spacing: 8) {
            if !w.welcome {
                IconButton("sidebar.left", "Toggle Navigator") {
                    if compact { compactRail.toggle() } else { w.rail.toggle() }
                }
                if w.canGoBack { IconButton("chevron.backward", "Go Back") { w.back() } }
            }
            Button {
                if w.checkout == nil { w.choose() } else { w.panel = .switcher }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "folder").foregroundStyle(.blue)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 5) {
                            Text(w.checkout == nil ? "Open Folder" : w.fileTitle).font(.headline).lineLimit(1)
                            Image(systemName: "chevron.down").font(.caption2).foregroundStyle(.secondary)
                        }
                        if !w.welcome, let branch = w.checkout?.branch, !branch.isEmpty {
                            Label(branch, systemImage: "arrow.triangle.branch").font(.caption).foregroundStyle(
                                .secondary
                            ).lineLimit(1)
                        }
                    }
                }
            }.buttonStyle(.plain).help(w.folder?.path ?? "Open a folder")
            Spacer()
            if w.welcome {
                Button(w.checkout == nil ? "Skip intro  →" : "Open my spec  →") {
                    if w.checkout == nil {
                        w.choose()
                    } else {
                        w.welcome = false
                        w.tour = false
                    }
                }.buttonStyle(.plain).foregroundStyle(.secondary)
            } else {
                IconButton("square.and.pencil", "New Session (⌘N)") { w.newSession() }
                if !compact {
                    IconButton("magnifyingglass", "Find in Activity (⌘F)") {
                        w.navigator = .activity
                        if w.page != .activity { w.navigate(.activity) }
                        w.showFind.toggle()
                    }
                }
                IconButton("arrow.clockwise", "Refresh workspace") {
                    w.scan()
                    w.refresh()
                }
                IconButton(
                    "sidebar.right", "Toggle Inspector",
                    on: supportsInspector && (right ? compactInspector : w.inspector)
                ) {
                    if right { compactInspector.toggle() } else { w.inspector.toggle() }
                }.disabled(!supportsInspector)
            }
        }
        .overlay {
            Button {
                w.setupProvider()
            } label: {
                HStack(spacing: 7) {
                    if let provider = w.provider {
                        Circle().fill(provider.valid ? Color.green : Color.orange).frame(width: 7, height: 7)
                        Text(provider.label).lineLimit(1)
                    } else {
                        Label("Setup Providers", systemImage: "server.rack").foregroundStyle(.blue)
                    }
                    Image(systemName: "chevron.down").font(.caption2).foregroundStyle(.secondary)
                }.padding(.horizontal, 13).padding(.vertical, 7).background(Color.tintFill, in: Capsule()).overlay(
                    Capsule().stroke(.quaternary))
            }.buttonStyle(.plain).frame(maxWidth: compact ? 165 : 280).offset(x: -32)
        }
    }
    @ViewBuilder var center: some View {
        switch w.page {
        case .overview: SpecOverview()
        case .editor: SpecEditor()
        case .activity: Activity()
        case .conversation: Conversation()
        case .board: WorkBoard()
        case .control: Control()
        case .settings: SettingsPane()
        case .file: CodeDocument(name: w.path, text: w.content)
        }
    }
}

#Preview("Welcome") {
    Shell().environmentObject(Workspace())
        .frame(width: 1180, height: 740)
}
