import IdleKit
import IdleUI
import SwiftUI

struct Activity: View {
    @EnvironmentObject var w: Workspace
    @FocusState var focus: Bool
    @FocusState var find: Bool
    @State private var anchor: String?
    @State private var expanded = Set<String>()
    var records: [TimelineRow] {
        w.rows.filter { row in w.raw || row.kind != .original }
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("All Activity").font(.headline)
                if let total = w.editor?.window?.activities { Text("\(total)").foregroundStyle(.secondary) }
                Spacer()
                if w.editor?.progress != nil { ProgressView().controlSize(.small) }
                Picker("Layout", selection: $w.raw) {
                    Text("Activity").tag(false)
                    Text("Raw").tag(true)
                }.pickerStyle(.segmented).labelsHidden().fixedSize()
                IconButton("magnifyingglass", "Find", on: w.showFind) { w.showFind.toggle() }
            }.padding(.horizontal, 15).frame(height: 45)
            Divider()
            if w.showFind {
                HStack {
                    TextField("Find a turn, step, file or commit", text: $w.query).textFieldStyle(.roundedBorder)
                        .focused($find)
                        .onSubmit { w.timeline(.find(surface: .editor, text: w.query)) }
                    Text("\(w.editor?.search.total ?? 0) matches").font(.caption)
                    IconButton("chevron.up", "Previous match") { w.timeline(.match(surface: .editor, delta: -1)) }
                    IconButton("chevron.down", "Next match") { w.timeline(.match(surface: .editor, delta: 1)) }
                    IconButton("xmark", "Clear search") {
                        w.query = ""
                        w.timeline(.find(surface: .editor, text: ""))
                        w.showFind = false
                    }
                }.padding(9).background(.bar).onAppear { find = true }
            }
            if case .failed(let error) = w.editor?.state {
                Text(error.message).foregroundStyle(.orange).padding(12)
            }
            if let gap = w.editor?.window?.gaps.first {
                Text(gap).font(.caption).foregroundStyle(.secondary).padding(9)
            }
            if records.isEmpty {
                ContentUnavailableView {
                    Label("No recorded activity", systemImage: "clock.arrow.circlepath")
                } description: {
                    Text("Git commits and recorded turns appear here.")
                } actions: {
                    Button("New Session") { w.newSession() }
                }
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(records, id: \.occurrence) { row in
                                let id = row.occurrence
                                let selected = w.focusedRow?.occurrence == id
                                VStack(alignment: .leading, spacing: 0) {
                                    HStack(spacing: 9) {
                                        GraphCell(geometry: row.graph).frame(
                                            width: min(82, CGFloat(w.editor?.window?.maxLane ?? 0) * 12 + 18))
                                        if let group = row.group, group.header {
                                            IconButton(
                                                group.expanded ? "chevron.down" : "chevron.right", "Toggle group"
                                            ) {
                                                w.timeline(.toggle(surface: .editor, group: group.id))
                                            }
                                        } else if let details = row.details {
                                            IconButton(
                                                details.expanded ? "chevron.down" : "chevron.right",
                                                "Toggle details"
                                            ) {
                                                w.timeline(.details(surface: .editor, occurrence: id))
                                            }
                                        }
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(w.raw ? "\(String(describing:row.kind))  ·  \(id)" : label(row))
                                                .font(w.raw ? .system(.callout, design: .monospaced) : .headline)
                                                .lineLimit(1).truncationMode(.middle)
                                            Text(subtitle(row)).font(.caption).foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 4)
                                        if let stamp = row.timestamp {
                                            Text(
                                                Date(timeIntervalSince1970: Double(stamp) / 1000), style: .relative
                                            ).font(.caption).foregroundStyle(.secondary)
                                        }
                                        IconButton("eye", "Quick Look") { w.showDocument(row) }
                                    }.padding(.horizontal, 10).frame(height: 56).contentShape(Rectangle())
                                        .onTapGesture {
                                            focus = true
                                            w.inspect(row)
                                            if !expanded.insert(id).inserted { expanded.remove(id) }
                                        }
                                    if expanded.contains(id) {
                                        VStack(alignment: .leading, spacing: 10) {
                                            if !row.preview.isEmpty {
                                                Text(row.preview).textSelection(.enabled).lineLimit(16)
                                            }
                                            HStack {
                                                Button("Open details") { w.showDocument(row) }.buttonStyle(.link)
                                                if let s = w.sessions.first(where: {
                                                    $0.session.history?.item == row.item
                                                }) {
                                                    Button("Open session") { w.select(s.session.id) }.buttonStyle(
                                                        .link)
                                                }
                                            }
                                        }.padding(.leading, 38).padding(.bottom, 14)
                                    }
                                    Divider().padding(.leading, 32)
                                }.background(selected ? Color.accentColor.opacity(0.13) : Color.clear).id(id)
                            }
                        }.scrollTargetLayout()
                    }
                    .scrollPosition(id: $anchor, anchor: .top)
                    .onChange(of: w.editor?.focusRevision) { _, _ in
                        if let id = w.editor?.focus { proxy.scrollTo(id, anchor: .center) }
                        if let selected = w.model?.history.timeline.selected {
                            w.focusedRow = w.rows.first { $0.occurrence == selected.occurrence }
                        }
                    }
                    .onChange(of: anchor) { _, id in
                        if let id {
                            w.timeline(
                                .visible(
                                    surface: .editor, anchor: id, groups: [],
                                    atNewest: id == records.first?.occurrence))
                        }
                    }
                    .focusable().focusEffectDisabled().focused($focus)
                    .onKeyPress(.upArrow) {
                        w.timeline(.move(surface: .editor, delta: -1))
                        return .handled
                    }
                    .onKeyPress(.downArrow) {
                        w.timeline(.move(surface: .editor, delta: 1))
                        return .handled
                    }
                    .onKeyPress(.space) {
                        if let row = w.focusedRow { w.showDocument(row) }
                        return .handled
                    }
                    .onKeyPress(.rightArrow) {
                        if let row = w.focusedRow { expanded.insert(row.occurrence) }
                        return .handled
                    }
                    .onKeyPress(.leftArrow) {
                        if let row = w.focusedRow { expanded.remove(row.occurrence) }
                        return .handled
                    }
                }
            }
            Divider()
            HStack {
                Button("Newer") { w.timeline(.page(surface: .editor, newer: true)) }.disabled(
                    w.editor?.window?.newer == nil)
                Button("Older") { w.timeline(.page(surface: .editor, newer: false)) }.disabled(
                    w.editor?.window?.older == nil)
                Spacer()
                Button(w.editor?.newActivity == true ? "New activity ↑" : "Latest") {
                    w.timeline(.latest(.editor))
                }
            }.buttonStyle(.link).padding(11)
        }
    }
    func subtitle(_ row: TimelineRow) -> String {
        let category =
            row.presentation.label.isEmpty ? String(describing: row.kind).capitalized : row.presentation.label
        let name =
            row.author.count == 64 && row.author.allSatisfy({ $0.isHexDigit })
            ? String(row.author.prefix(10)) : row.author
        var parts = [String]()
        for field in [category, row.session, name]
        where !field.isEmpty && field != label(row) && !parts.contains(field) {
            parts.append(field)
        }
        return parts.joined(separator: "  ·  ")
    }

    func label(_ row: TimelineRow) -> String {
        if let group = row.group, group.header, !group.summary.isEmpty { return group.summary }
        if let path = row.presentation.filePath, !path.isEmpty { return path }
        if case .commit(_, let oid) = row.address {
            return row.preview.split(separator: "\n").first.map(String.init) ?? "Commit " + String(oid.prefix(10))
        }
        return [row.presentation.title, row.preview, row.title].first(where: { !$0.isEmpty })
            ?? String(describing: row.kind).capitalized
    }
}
