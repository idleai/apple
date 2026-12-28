import IdleKit
import IdleUI
import SwiftUI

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
