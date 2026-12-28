import IdleKit
import SwiftUI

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
