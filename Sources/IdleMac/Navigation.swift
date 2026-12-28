import AppTypes
import IdleKit
import SwiftUI

struct NavRow: View {
    let label, icon: String
    let active: Bool
    let count: String
    let action: () -> Void
    init(_ label: String, _ icon: String, active: Bool = false, count: String = "", action: @escaping () -> Void) {
        self.label = label
        self.icon = icon
        self.active = active
        self.count = count
        self.action = action
    }
    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: icon).frame(width: 18).foregroundStyle(
                    active ? Color.accentColor : Color.secondary)
                Text(label).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
                if !count.isEmpty { Text(count).font(.caption).foregroundStyle(.secondary) }
            }.padding(.horizontal, 8).frame(height: 29)
                .background(
                    active ? Color.accentColor.opacity(0.17) : .clear, in: RoundedRectangle(cornerRadius: 7)
                )
                .contentShape(Rectangle())
        }.buttonStyle(.plain).help(label).accessibilityAddTraits(active ? .isSelected : [])
    }
}

struct Rail: View {
    @EnvironmentObject var w: Workspace
    @State private var filter = ""
    func caption(_ text: String) -> some View {
        Text(text).font(.caption.weight(.semibold)).foregroundStyle(.secondary).padding(.leading, 8).padding(
            .top, 15
        ).padding(.bottom, 4)
    }
    func matches(_ text: String) -> Bool { filter.isEmpty || text.localizedCaseInsensitiveContains(filter) }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                ForEach(Navigator.allCases, id: \.self) { n in
                    IconButton(n.icon, n.rawValue, on: w.navigator == n) { w.navigator = n }
                    if n != .views { Spacer() }
                }
            }.padding(.horizontal, 12).frame(height: 45)
                .onChange(of: w.navigator) { _, _ in filter = "" }
                .onChange(of: w.checkout?.id) { _, _ in filter = "" }
            Divider()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 1) {
                    Text(w.navigator.rawValue).font(.system(size: 15, weight: .semibold)).padding(.leading, 8)
                        .padding(.vertical, 7)
                    switch w.navigator {
                    case .activity: activity
                    case .spec: spec
                    case .files:
                        TextField("Filter files", text: $filter).textFieldStyle(.roundedBorder).padding(4)
                        ForEach(w.files.filter(matches), id: \.self) { path in
                            NavRow(path, "doc", active: w.page == .file && w.path == path) { w.openFile(path) }
                        }
                    case .views:
                        NavRow("Delivery board", "rectangle.split.3x1", active: w.page == .board) {
                            w.navigate(.board)
                        }
                        NavRow("Check status", "checklist") {
                            w.navigate(.overview)
                            w.validate()
                        }
                        NavRow("Changes", "pencil", count: String(w.edits.count)) { w.navigate(.overview) }
                    }
                }.padding(9)
            }
            Divider()
            VStack(spacing: 2) {
                NavRow("Watchdog", "infinity", active: w.page == .control, count: "Idle") { w.navigate(.control) }
                NavRow("Workspace Settings", "gearshape", active: w.page == .settings) { w.navigate(.settings) }
            }.padding(9)
        }.background(.bar)
    }
    @ViewBuilder var spec: some View {
        NavRow("Overview", "book", active: w.page == .overview) { w.navigate(.overview) }
        NavRow("New product…", "plus") { w.panel = .goal }
        TextField("Filter spec", text: $filter).textFieldStyle(.roundedBorder).padding(4)
        ForEach(["workspace", "product", "module", "platform"], id: \.self) { format in
            let files = w.docs.filter {
                format == "platform"
                    ? !["workspace", "product", "module"].contains($0.format) : $0.format == format
            }
            if !files.isEmpty {
                caption(format == "platform" ? "Platforms and other files" : format.capitalized)
                ForEach(files) { doc in
                    if matches(doc.name) || matches(doc.path) {
                        NavRow(
                            doc.name, doc.issue == nil ? "doc.text" : "exclamationmark.triangle",
                            active: w.page == .editor && w.selectedDoc == doc.id && w.flowID.isEmpty,
                            count: w.edits[doc.id] != nil
                                ? "Edited" : doc.flows.isEmpty ? "" : String(doc.flows.count)
                        ) { w.edit(doc.id) }
                    }
                    if (w.selectedDoc == doc.id && w.page == .editor) || !filter.isEmpty {
                        ForEach(doc.flows.filter { matches($0.id) || matches($0.story) }) { flow in
                            NavRow(
                                flow.id, flow.locked ? "lock" : "point.3.connected.trianglepath.dotted",
                                active: w.flowID == flow.id && doc.id == w.selectedDoc
                            ) {
                                w.edit(doc.id, flow: flow.id)
                            }.padding(.leading, 12)
                        }
                    }
                }
            }
        }
    }
    @ViewBuilder var activity: some View {
        NavRow("All Activity", "clock.arrow.circlepath", active: w.page == .activity) {
            w.navigate(.activity)
            w.refresh()
        }
        NavRow("Open Failures", "xmark.circle", active: w.page == .board && w.issuesOnly) {
            w.navigate(.board)
            w.issuesOnly = true
        }
        caption("Watchdog")
        NavRow("Decisions", "point.3.connected.trianglepath.dotted", active: w.page == .control) {
            w.navigate(.control)
        }
        NavRow("Linked spec", "book") {
            w.navigate(.overview)
            w.navigator = .spec
        }
        HStack {
            caption("Sessions")
            Spacer()
            IconButton("plus", "New Session") { w.newSession() }.padding(.top, 8)
        }
        if w.sessions.isEmpty { NavRow("New Session…", "square.and.pencil") { w.newSession() } }
        ForEach(w.sessions, id: \.session.id) { session in
            let id = session.session.id
            NavRow(
                session.session.title, "bubble.left", active: w.page == .conversation && w.selection == id,
                count: w.sending == id ? "Running" : w.drafts[id] == nil ? "" : "Draft"
            ) { w.select(id) }
            .contextMenu { Button("New Linked Session…") { w.newSession(parent: id) } }
        }
    }
}

struct Inspector: View {
    @EnvironmentObject var w: Workspace
    @ViewBuilder func section(_ name: String, _ value: String) -> some View {
        if !value.isEmpty {
            VStack(alignment: .leading, spacing: 5) {
                Text(name).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text(value).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                switch w.page {
                case .editor:
                    Text(w.selectedStep != nil ? "Selection" : "Specification").font(.headline)
                    if let step = w.selectedStep {
                        section("ID", step.id)
                        section("Instruction", step.text)
                        section("Actor", step.actor)
                        section("When", step.condition)
                        if !step.reference.isEmpty {
                            Button("Open \(step.reference)") { w.follow(step) }.buttonStyle(.link)
                        }
                    } else if let flow = w.flow {
                        section("Feature", flow.feature)
                        section("Goal", flow.goal)
                        section("Actor", flow.role)
                        if flow.locked { Label("Locked for reconciliation", systemImage: "lock") }
                    } else if let doc = w.selected {
                        section("Purpose", doc.purpose)
                        section("Type", doc.format)
                        section("Flows", String(doc.flows.count))
                    }
                    Divider()
                    section("Defined in", w.selectedDoc)
                    Button("Show YAML") { w.yaml = true }.buttonStyle(.link)
                case .conversation:
                    Text("Session").font(.headline)
                    section("Title", w.session?.session.title ?? "")
                    section("Host", "This Mac")
                    section("Provider", w.provider?.label ?? "No connection selected")
                    section("Status", w.selection == w.sending && w.sending != nil ? "Running" : "Idle")
                    if let turn = w.selectedTurn, turn.input.sessionId == w.selection {
                        Divider()
                        section("Input", turn.text ?? "Unavailable")
                        section("Author", turn.contributor.contributorId)
                        section("Request", turn.input.request.requestId)
                        if let reply = w.answer(turn) {
                            section("Outcome", reply.status)
                            section("Turn", reply.turnId)
                        }
                    }
                    Divider()
                    section("History item", w.model?.sessions.selectedHistory?.item ?? "")
                    Button("New Linked Session…") { w.newSession(parent: w.selection) }
                case .file:
                    Text("Working tree").font(.headline)
                    section("Path", w.path)
                    section("Branch", w.checkout?.branch ?? "")
                default:
                    if let row = w.focusedRow {
                        Text(
                            row.presentation.label.isEmpty
                                ? String(describing: row.kind).capitalized : row.presentation.label
                        ).font(.headline)
                        section("Activity", row.title)
                        section("Session", row.session)
                        section("Author", row.author)
                        if let stamp = row.timestamp {
                            section("Recorded", Date(timeIntervalSince1970: Double(stamp) / 1000).formatted())
                        }
                        section("Preview", row.preview)
                        Button("Open details") { w.showDocument(row) }.buttonStyle(.link)
                        switch row.address {
                        case .record(let address):
                            section("Operation", address.record.operation)
                            section("Source", String(describing: address.source))
                            Button("Encoded record") { w.showDocument(row, target: .record) }.buttonStyle(.link)
                            Button("Operation JSON") { w.showDocument(row, target: .operationJson) }.buttonStyle(
                                .link)
                            Button("Original") { w.showDocument(row, target: .original) }.buttonStyle(.link)
                            if row.kind == .file {
                                Button("Changes") { w.showDocument(row, target: .diff) }.buttonStyle(.link)
                                Button("Source") { w.showDocument(row, target: .file) }.buttonStyle(.link)
                            }
                        case .commit(_, let oid): section("Commit", oid)
                        case .commitFile(let change):
                            section("File", change.path)
                            section("Commit", change.oid)
                        }
                        ForEach(Array(row.relationships.enumerated()), id: \.offset) { _, link in
                            if let parent = link.parent {
                                Button {
                                    w.timeline(.seek(surface: .editor, occurrence: parent))
                                } label: {
                                    Label(
                                        parent.hasPrefix("git:")
                                            ? "Based on "
                                                + String(parent.split(separator: ":").last?.prefix(10) ?? "")
                                            : "Go to " + String(describing: link.kind),
                                        systemImage: "arrow.turn.up.left")
                                }.buttonStyle(.link)
                            } else if let reason = link.unresolved {
                                section("Missing link", reason)
                            }
                        }
                        section("Details", row.unavailable ?? "")
                    } else {
                        Text("Inspector").font(.headline)
                        Text("Select a row to inspect its source and recorded details.").foregroundStyle(
                            .secondary)
                    }
                }
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
        }.background(.bar)
    }
}
