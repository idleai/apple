import AppTypes
import IdleKit
import SwiftUI
import UniformTypeIdentifiers

enum Navigator: String, CaseIterable {
    case files = "Files"
    case spec = "Spec"
    case activity = "Activity"
    case views = "Views"
    var icon: String {
        switch self {
        case .files: "folder"
        case .spec: "book"
        case .activity: "clock.arrow.circlepath"
        case .views: "rectangle.split.2x1"
        }
    }
}
enum Page: Equatable {
    case overview, editor, activity, conversation, board, control, settings, file
}
enum Panel: String, Identifiable {
    case providers, newSession, switcher, goal, review, preview, field, screen
    var id: String { rawValue }
}

@MainActor
final class Workspace: ObservableObject {
    @Published var welcome = true
    @Published var tour = false
    @Published var navigator = Navigator.spec
    @Published var page = Page.overview
    @Published var panel: Panel?
    @Published var rail = true
    @Published var inspector = true
    @Published var busy = false
    @Published var notice: String?
    @Published var checkout: Checkout?
    @Published var model: ViewModel?
    @Published var provider: Provider?
    @Published var docs: [SpecFile] = []
    @Published var selectedDoc = ""
    @Published var flowID = ""
    @Published var selectedStep: Step?
    @Published var yaml = false
    @Published var field: FieldEdit?
    @Published var screen: ScreenInfo?
    @Published var platformFile = ""
    @Published var edits = [String: SpecChange]()
    @Published var review = [SpecChange]()
    @Published var files = [String]()
    @Published var path = ""
    @Published var content = ""
    @Published var recent = UserDefaults.standard.stringArray(forKey: "recent") ?? []
    @Published var worktrees = [String]()
    @Published var branches = [String: String]()
    @Published var query = ""
    @Published var showFind = false
    @Published var preview = [IdleKit.Document]()
    @Published var focusedRow: TimelineRow?
    @Published var drafts = [String: String]()
    @Published var sending: String?
    @Published var output = ""
    @Published var starting = false
    @Published var check: String?
    @Published var runningCheck = false
    @Published var issuesOnly = false
    @Published var newParent: String?
    @Published var selectedTurn: SessionPromptView?
    @Published var raw = false
    private var entries = [String]()
    private var bridge: Bridge?
    private var generation = UUID()
    private var worker: Task<Void, Never>?
    private var past: [Location] = []
    private var draftsURL: URL? { checkout?.directory.appendingPathComponent("drafts.json") }
    private var editURL: URL? { checkout?.directory.appendingPathComponent("edits.json") }
    private struct Location {
        let page: Page
        let doc, flow, file: String
        let session: String?
        let navigator: Navigator
    }

    var sessions: [SessionView] { model?.sessions.sessions ?? [] }
    var selection: String? { model?.sessions.selected }
    var session: SessionView? { sessions.first { $0.session.id == selection } }
    var selected: SpecFile? { docs.first { $0.path == selectedDoc } }
    var rendered: SpecFile? {
        guard !yaml, let edit = edits[selectedDoc] else { return selected }
        return SpecFile(path: edit.path, source: edit.text)
    }
    var flow: Flow? { rendered?.flows.first { $0.id == flowID } }
    var editor: TimelineSurfaceView? { model?.history.timeline.editor }
    var rows: [TimelineRow] { editor?.window?.rows ?? [] }
    var folder: URL? { checkout?.folder }
    var canGoBack: Bool { !past.isEmpty }
    var hasRunning: Bool { sending != nil || starting }
    var fileTitle: String { folder?.lastPathComponent ?? "Idle" }
    var title: String { page == .conversation ? session?.session.title ?? "Conversation" : fileTitle }
    var showProvidersOnOpen = false

    static func data<T: Decodable>(_ url: URL?, as: T.Type) -> T? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    func write<T: Encodable>(_ value: T, to url: URL?) {
        guard let url else { return }
        do { try JSONEncoder().encode(value).write(to: url, options: .atomic) } catch {
            notice = error.localizedDescription
        }
    }

    func start() {
        if let path = ProcessInfo.processInfo.arguments.dropFirst().first(where: {
            $0.hasPrefix("/") && FileManager.default.fileExists(atPath: $0)
        }) {
            open(URL(fileURLWithPath: path))
        } else if let path = recent.first, FileManager.default.fileExists(atPath: path) {
            open(URL(fileURLWithPath: path))
        }
    }

    func setupProvider() {
        if checkout != nil {
            panel = .providers
        } else {
            showProvidersOnOpen = true
            choose()
        }
    }

    func choose(goal: Bool = false) {
        if goal && checkout != nil {
            welcome = false
            tour = false
            panel = .goal
            return
        }
        let picker = NSOpenPanel()
        picker.canChooseFiles = false
        picker.canChooseDirectories = true
        picker.canCreateDirectories = true
        picker.prompt = "Open Workspace"
        picker.allowsMultipleSelection = false
        if picker.runModal() == .OK, let url = picker.url {
            open(url, goal: goal)
        } else {
            showProvidersOnOpen = false
        }
    }

    func chooseSpec() {
        let panel = NSOpenPanel()
        panel.prompt = "Open Spec"
        panel.directoryURL = folder
        panel.allowedContentTypes = [.yaml]
        guard panel.runModal() == .OK, let file = panel.url else { return }
        open(file)
    }

    func open(_ url: URL, goal: Bool = false) {
        guard !runningCheck, !busy else {
            notice = "Wait for the current operation to finish."
            return
        }
        let url = url.standardizedFileURL.resolvingSymlinksInPath()
        let explicit = ["yaml", "yml"].contains(url.pathExtension) && !url.hasDirectoryPath
        let folder =
            explicit
            ? (self.folder.flatMap { url.path.hasPrefix($0.path + "/") ? $0 : nil }
                ?? url.deletingLastPathComponent()) : url
        let entry = explicit ? String(url.path.dropFirst(folder.path.count + 1)) : nil
        let setup = showProvidersOnOpen
        showProvidersOnOpen = false
        guard !hasRunning else {
            notice = "Finish or stop this turn before changing folders."
            return
        }
        let token = UUID()
        generation = token
        busy = true
        panel = nil
        notice = nil
        Task {
            do {
                let (context, client, files, worktrees, branches, docs, config, entries) = try await Task.detached
                {
                    let context = try Checkout.open(folder)
                    let root = context.folder
                    let git = try? Checkout.git(
                        root, ["ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", "."])
                    var files = git?.split(separator: "\0").prefix(12000).map(String.init) ?? []
                    if files.isEmpty {
                        files =
                            (try? FileManager.default.contentsOfDirectory(atPath: root.path).filter {
                                !$0.hasPrefix(".")
                            }) ?? []
                    }
                    let wt = (try? Checkout.git(root, ["worktree", "list", "--porcelain", "-z"])) ?? ""
                    var worktrees = [String]()
                    var branches = [String: String]()
                    for field in wt.split(separator: "\0") {
                        if field.hasPrefix("worktree ") { worktrees.append(String(field.dropFirst(9))) }
                        if let path = worktrees.last {
                            if field.hasPrefix("branch refs/heads/") {
                                branches[path] = String(field.dropFirst("branch refs/heads/".count))
                            }
                            if field == "detached" { branches[path] = "Detached HEAD" }
                        }
                    }
                    var entries = UserDefaults.standard.stringArray(forKey: context.id + ".entries") ?? []
                    entries.removeAll {
                        !FileManager.default.fileExists(atPath: root.appendingPathComponent($0).path)
                    }
                    let initial = try SpecStore(context, entries: entries).scan()
                    if let entry, !initial.contains(where: { $0.id == entry }) { entries.append(entry) }
                    let docs = try entry == nil ? initial : SpecStore(context, entries: entries).scan()
                    let provider = try? JSONDecoder().decode(
                        Provider.self,
                        from: Data(contentsOf: context.directory.appendingPathComponent("provider.json")))
                    return (
                        context, try Bridge(context), files.sorted(), worktrees, branches, docs, provider, entries
                    )
                }.value
                guard generation == token else { return }
                let last = UserDefaults.standard.string(forKey: context.id + ".session")
                let view = try await client.open(connected: config?.valid == true, selected: last)
                guard generation == token else { return }
                checkout = context
                bridge = client
                model = view
                self.files = files
                self.docs = docs
                self.worktrees = worktrees
                self.branches = branches
                self.entries = entries
                UserDefaults.standard.set(entries, forKey: context.id + ".entries")
                provider = config
                drafts = Self.data(draftsURL, as: [String: String].self) ?? [:]
                edits = Self.data(editURL, as: [String: SpecChange].self) ?? [:]
                recent = Array(([context.folder.path] + recent.filter { $0 != context.folder.path }).prefix(12))
                UserDefaults.standard.set(recent, forKey: "recent")
                review = []
                focusedRow = nil
                selectedStep = nil
                selectedTurn = nil
                path = ""
                content = ""
                raw = false
                query = ""
                showFind = false
                check = nil
                past = []
                yaml = false
                issuesOnly = false
                selectedDoc = UserDefaults.standard.string(forKey: context.id + ".doc") ?? ""
                flowID = UserDefaults.standard.string(forKey: context.id + ".flow") ?? ""
                if selected == nil {
                    selectedDoc = ""
                    flowID = ""
                }
                let previous = UserDefaults.standard.string(forKey: context.id + ".page")
                if previous == "conversation" && view.sessions.selected != nil {
                    navigator = .activity
                    page = .conversation
                } else if previous == "activity" {
                    navigator = .activity
                    page = .activity
                } else {
                    navigator = .spec
                    page = selected == nil ? .overview : .editor
                }
                welcome = false
                tour = false
                busy = false
                if let entry {
                    navigator = .spec
                    edit(entry, remember: false)
                } else if page == .editor {
                    yaml = edits[selectedDoc] != nil || selected?.issue != nil
                }
                if goal { panel = .goal } else if setup { panel = .providers }
            } catch {
                guard generation == token else { return }
                notice = error.localizedDescription
                busy = false
            }
        }
    }

    func navigate(_ target: Page, remember: Bool = true) {
        if remember {
            past.append(
                Location(
                    page: page, doc: selectedDoc, flow: flowID, file: path, session: selection,
                    navigator: navigator))
            if past.count > 64 { past.removeFirst() }
        }
        page = target
        selectedStep = nil
        showFind = false
        issuesOnly = false
        if let id = checkout?.id { UserDefaults.standard.set(String(describing: page), forKey: id + ".page") }
    }
    func back() {
        guard let previous = past.popLast() else { return }
        navigator = previous.navigator
        switch previous.page {
        case .editor: edit(previous.doc, flow: previous.flow, remember: false)
        case .conversation: if let id = previous.session { select(id, remember: false) }
        case .file: openFile(previous.file, remember: false)
        default: navigate(previous.page, remember: false)
        }
    }
    func edit(_ doc: String, flow: String = "", remember: Bool = true) {
        navigate(.editor, remember: remember)
        selectedDoc = doc
        flowID = flow
        yaml = edits[doc] != nil || selected?.issue != nil
        if let id = checkout?.id {
            UserDefaults.standard.set(doc, forKey: id + ".doc")
            UserDefaults.standard.set(flow, forKey: id + ".flow")
        }
    }
    func follow(_ step: Step) {
        let key = step.reference.split(separator: "@").last.map(String.init) ?? ""
        let parts = step.reference.split(separator: "@")
        let file = parts.count == 2 ? docs.compactMap { $0.modules[String(parts[0])] }.first : nil
        let candidates = docs.filter { doc in file.map { doc.path.hasSuffix("/" + $0) || doc.path == $0 } ?? true }
        for doc in candidates {
            if let flow = doc.flows.first(where: { flow in
                step.isAction ? flow.actions.contains(where: { $0.id == key }) : flow.id == key
            }) {
                edit(doc.path, flow: flow.id)
                return
            }
        }
        notice = "Couldn’t locate \(step.reference) in this workspace."
    }
    func openFile(_ file: String, remember: Bool = true) {
        if docs.contains(where: { $0.path == file }) {
            edit(file)
            return
        }
        guard let root = folder else { return }
        let source = root.appendingPathComponent(file).resolvingSymlinksInPath().standardizedFileURL
        do {
            let facts = try source.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard source.path.hasPrefix(root.path + "/"), facts.isRegularFile == true,
                let size = facts.fileSize, size < 2 * 1024 * 1024
            else { throw IdleError("Only text files under 2 MiB inside this folder can be previewed.") }
            let text = try String(contentsOf: source, encoding: .utf8)
            navigate(.file, remember: remember)
            path = file
            content = text
        } catch { notice = error.localizedDescription }
    }

    func updateDraft(_ text: String, session: String) {
        drafts[session] = text.isEmpty ? nil : text
        write(drafts, to: draftsURL)
    }
    func changeSource(_ text: String, for doc: SpecFile) {
        guard selectedDoc == doc.id else { return }
        check = nil
        let base = edits[doc.id]?.base ?? doc.source
        edits[doc.id] = text == base ? nil : SpecChange(path: doc.path, base: base, text: text)
        write(edits, to: editURL)
    }
    func beginField(_ label: String, _ keys: [String]) {
        guard let doc = selected else { return }
        do {
            field = try FieldEdit(
                label: label, path: doc.path, source: edits[doc.id]?.text ?? doc.source, keys: keys)
            panel = .field
        } catch { notice = error.localizedDescription }
    }

    func showScreen(_ name: String, in file: SpecFile) {
        guard let screen = file.screenInfo.first(where: { $0.id == name }) else {
            notice = "Missing screen " + name
            return
        }
        platformFile = file.path
        self.screen = screen
        panel = .screen
    }

    func showReview() {
        if let edit = edits[selectedDoc] {
            review = [edit]
            panel = .review
        }
    }
    func scan() {
        guard let checkout else { return }
        do {
            try checkout.checkBranch()
            docs = try SpecStore(checkout, entries: entries).scan()
        } catch { notice = error.localizedDescription }
    }
    func validate(save: Bool = false, changes: [SpecChange] = []) {
        guard let checkout, !runningCheck else { return }
        let token = generation
        let entries = self.entries
        runningCheck = true
        check = nil
        Task {
            defer { if token == generation { runningCheck = false } }
            do {
                let message = try await Task.detached {
                    let store = SpecStore(checkout, entries: entries)
                    if save { return try store.saveAndRecord(changes) }
                    return try store.validate(changes)
                }.value
                guard token == generation else { return }
                check = message.isEmpty ? "Spec checks passed." : message
                if save {
                    for change in changes { edits.removeValue(forKey: change.path) }
                    write(edits, to: editURL)
                    panel = nil
                    scan()
                    navigator = .spec
                    for change in changes where !files.contains(change.path) { files.append(change.path) }
                    files.sort()
                    if let file = changes.first?.path {
                        let flows = docs.first(where: { $0.path == file })?.flows ?? []
                        let previous = selectedDoc == file ? flows.first(where: { $0.id == flowID }) : nil
                        edit(file, flow: previous?.id ?? flows.first?.id ?? "")
                    }
                    refresh()
                }
            } catch { if token == generation { check = error.localizedDescription } }
        }
    }

    func update(_ action: @escaping (Bridge) async throws -> ViewModel, then: (() -> Void)? = nil) {
        guard let bridge else { return }
        Task {
            do {
                let view = try await action(bridge)
                guard bridge === self.bridge else { return }
                self.model = view
                then?()
            } catch { if bridge === self.bridge { notice = error.localizedDescription } }
        }
    }
    func timeline(_ event: TimelineEvent) { update { try await $0.timeline(event) } }
    func refresh() {
        let ready = provider?.valid == true
        update { try await $0.refresh(connected: ready) }
    }
    func inspect(_ row: TimelineRow) {
        focusedRow = row
        inspector = true
        timeline(.select(surface: .editor, occurrence: row.occurrence, open: false))
    }
    func importArchive() {
        guard let bridge, !busy, !hasRunning else { return }
        let picker = NSOpenPanel()
        picker.directoryURL = folder
        picker.canChooseDirectories = true
        picker.canChooseFiles = false
        picker.showsHiddenFiles = true
        picker.prompt = "Copy into Activity"
        picker.message =
            "Choose an EditChain archive for this checkout. Idle copies its logs and blobs to Application Support and builds a separate index. The original stays unchanged."
        guard picker.runModal() == .OK, let url = picker.url else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                model = try await bridge.importArchive(url)
                navigator = .activity
                navigate(.activity)
            } catch { notice = error.localizedDescription }
        }
    }
    func showDocument(_ row: TimelineRow, target: OpenTarget? = nil) {
        guard let bridge else { return }
        Task {
            do {
                let documents = try await bridge.documents(row, target: target)
                guard bridge === self.bridge else { return }
                preview = documents
                panel = .preview
            } catch { if bridge === self.bridge { notice = error.localizedDescription } }
        }
    }
    func newSession(parent: String? = nil) {
        guard checkout != nil else {
            choose()
            return
        }
        newParent = parent
        panel = .newSession
    }
    func create(_ title: String) {
        guard let bridge, !busy else { return }
        busy = true
        Task {
            defer { if bridge === self.bridge { busy = false } }
            do {
                let created = try await bridge.create(title: title, parent: newParent)
                guard bridge === self.bridge else { return }
                panel = nil
                navigate(.conversation)
                model = created
                navigator = .activity
                selectedTurn = nil
                if let id = checkout?.id { UserDefaults.standard.set(selection, forKey: id + ".session") }
            } catch { if bridge === self.bridge { notice = error.localizedDescription } }
        }
    }
    func select(_ id: String, remember: Bool = true) {
        guard let bridge else { return }
        let from = Location(
            page: page, doc: selectedDoc, flow: flowID, file: path, session: selection, navigator: navigator)
        update(
            { try await $0.select(id) },
            then: { [weak self] in
                guard let self else { return }
                if remember { self.past.append(from) }
                self.navigate(.conversation, remember: false)
                self.navigator = .activity
                self.selectedTurn = nil
                UserDefaults.standard.set(id, forKey: bridge.checkout.id + ".session")
            })
    }
    func configure(_ config: Provider?) {
        guard let checkout, !hasRunning else { return }
        let destination = checkout.directory.appendingPathComponent("provider.json")
        do {
            try checkout.checkBranch()
            if let config {
                try JSONEncoder().encode(config).write(to: destination, options: .atomic)
            } else if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            provider = config
            panel = nil
            refresh()
        } catch { notice = error.localizedDescription }
    }
    func prompts(_ id: String) -> [SessionPromptView] {
        (model?.sessions.prompts ?? []).filter { $0.input.sessionId == id && $0.runtime != nil }.sorted {
            order($0) < order($1)
        }
    }
    func order(_ p: SessionPromptView) -> UInt64 {
        switch p.runtime?.state {
        case .ordered(let d), .running(let d, _), .completed(let d, _, _): d.order
        default: UInt64.max
        }
    }
    func answer(_ p: SessionPromptView) -> SessionTranscript? {
        model?.sessions.transcripts.first { $0.input == p.input }
    }
    func send() {
        guard !hasRunning, !busy, page == .conversation, let bridge, let provider, let session = selection,
            let text = drafts[session], !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            self.session?.actions.contains(.submitInput) == true
        else { return }
        let previous = prompts(session)
        let destination = bridge.checkout.directory.appendingPathComponent("destination-" + session + ".json")
        if FileManager.default.fileExists(atPath: destination.path),
            Self.data(destination, as: Provider.self) != provider
        {
            notice = "This conversation uses a different provider. Restore its connection or start a new session."
            return
        }
        let past = previous.flatMap { p -> [[String: String]] in
            guard let reply = answer(p), reply.status == "Succeeded", let prompt = p.text else { return [] }
            return [["role": "user", "content": prompt], ["role": "assistant", "content": reply.text]]
        }
        let key = Bridge.newID()
        starting = true
        worker = Task {
            defer {
                sending = nil
                output = ""
                worker = nil
                starting = false
            }
            do {
                if !FileManager.default.fileExists(atPath: destination.path) {
                    try JSONEncoder().encode(provider).write(to: destination, options: .withoutOverwriting)
                }
                model = try await bridge.submit(text, to: session, key: key)
                if drafts[session] == text { updateDraft("", session: session) }
                sending = session
                starting = false
                let result: ResultMessage
                do {
                    try Task.checkCancellation()
                    try bridge.checkout.checkBranch()
                    let reply = try await provider.answer(
                        text, past: past, folder: bridge.checkout.folder,
                        resume: bridge.checkout.directory.appendingPathComponent("acp-" + session)
                    ) { [self] text in
                        Task { @MainActor in if self.sending == session { self.output = text } }
                    }
                    result = ResultMessage(
                        session: session, request: key.requestId, text: reply, outcome: .succeeded)
                } catch {
                    result = ResultMessage(
                        session: session, request: key.requestId,
                        text: Task.isCancelled ? output : error.localizedDescription,
                        outcome: Task.isCancelled ? .cancelled : .failed)
                }
                model = try await Task.detached { try await bridge.finish(result) }.value
            } catch {
                notice = error.localizedDescription
                refresh()
            }
        }
    }
    func stop() { worker?.cancel() }
}
