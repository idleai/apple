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
