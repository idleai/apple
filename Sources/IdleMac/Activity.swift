import AppTypes
import IdleKit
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

struct GraphCell: View {
    let geometry: TimelineGeometry
    var body: some View {
        Canvas { c, size in
            let colors: [Color] = [.blue, .mint, .purple, .orange, .indigo]
            func x(_ lane: UInt32) -> CGFloat { min(size.width - 5, CGFloat(lane) * 12 + 7) }
            func line(_ a: UInt32, _ b: UInt32, _ y: CGFloat, _ z: CGFloat) {
                var p = Path()
                p.move(to: CGPoint(x: x(a), y: y))
                p.addCurve(
                    to: CGPoint(x: x(b), y: z),
                    control1: CGPoint(x: x(a), y: (y + z) / 2), control2: CGPoint(x: x(b), y: (y + z) / 2))
                c.stroke(p, with: .color(colors[Int(a) % colors.count].opacity(0.55)), lineWidth: 1.4)
            }
            for lane in geometry.above { line(lane, lane, 0, size.height / 2) }
            for lane in geometry.below { line(lane, lane, size.height / 2, size.height) }
            for link in geometry.transitions { line(link.field0, link.field1, 0, size.height) }
            c.fill(
                Path(ellipseIn: CGRect(x: x(geometry.lane) - 4.5, y: size.height / 2 - 4.5, width: 9, height: 9)),
                with: .color(colors[Int(geometry.lane) % colors.count]))
        }.clipped()
    }
}

struct Conversation: View {
    @EnvironmentObject var w: Workspace
    @FocusState private var typing: Bool
    var body: some View {
        if let session = w.session {
            let id = session.session.id
            let prompts = w.prompts(id)
            let pending = prompts.last.map { w.answer($0) == nil } ?? false
            VStack(spacing: 0) {
                HStack {
                    Text(session.session.title).font(.headline).lineLimit(1)
                    Spacer()
                    if let parent = session.session.parent {
                        Button("Parent Session") { w.select(parent) }.buttonStyle(.link)
                    }
                    Button("New Linked Session") { w.newSession(parent: id) }.buttonStyle(.link)
                }.padding(.horizontal, 16).frame(height: 45)
                Divider()
                if prompts.isEmpty {
                    ContentUnavailableView {
                        Label("Start the conversation", systemImage: "bubble.left.and.text.bubble.right")
                    } description: {
                        Text("This session is empty. Send the first message when you’re ready.")
                    }
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 18) {
                                ForEach(prompts, id: \.input.request.requestId) { prompt in
                                    VStack(alignment: .leading, spacing: 10) {
                                        Label("You", systemImage: "person.crop.circle").font(.headline)
                                            .foregroundStyle(.secondary)
                                        Text(verbatim: prompt.text ?? "Prompt unavailable").textSelection(.enabled)
                                            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                                            .background(Color.tintFill, in: RoundedRectangle(cornerRadius: 9))
                                        if let reply = w.answer(prompt) {
                                            Label(
                                                reply.status,
                                                systemImage: reply.status == "Succeeded"
                                                    ? "checkmark.circle" : "exclamationmark.circle"
                                            )
                                            .font(.caption.bold()).foregroundStyle(
                                                reply.status == "Succeeded" ? Color.green : Color.orange)
                                            Text(verbatim: reply.text).textSelection(.enabled).lineSpacing(3)
                                        } else if w.sending == id {
                                            HStack {
                                                ProgressView().controlSize(.small)
                                                Text("Working…").foregroundStyle(.secondary)
                                            }
                                            if !w.output.isEmpty {
                                                Text(verbatim: w.output).textSelection(.enabled)
                                            }
                                        } else {
                                            Label(
                                                "Delivery is unresolved. Refresh to check the original request.",
                                                systemImage: "clock"
                                            ).foregroundStyle(.orange)
                                            Button("New Linked Session") { w.newSession(parent: id) }
                                        }
                                    }.padding(14).contentShape(Rectangle()).onTapGesture {
                                        w.selectedTurn = prompt
                                        w.inspector = true
                                    }
                                    Divider()
                                }
                                Color.clear.frame(height: 1).id("last")
                            }.padding(10)
                        }.onAppear { proxy.scrollTo("last") }.onChange(of: prompts.count) { _, _ in
                            proxy.scrollTo("last")
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Label(session.session.title, systemImage: "bubble.left").font(.caption.bold()).lineLimit(1)
                        Text("·  This Mac").font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        if let provider = w.provider {
                            Text(provider.label).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    let draft = Binding(get: { w.drafts[id] ?? "" }, set: { w.updateDraft($0, session: id) })
                    PromptEditor(value: draft, submit: w.send).frame(minHeight: 58, maxHeight: 98).id(id)
                    HStack {
                        if !session.actions.contains(.submitInput) {
                            Button("Set up a provider to send") { w.panel = .providers }.buttonStyle(.link)
                        } else {
                            Text("Return for a new line").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if w.sending == id {
                            Button("Stop", systemImage: "stop.fill") { w.stop() }.tint(.red)
                        } else {
                            Text("⌘ Return").font(.caption).foregroundStyle(.secondary)
                            Button("Send", systemImage: "arrow.up") { w.send() }.buttonStyle(.borderedProminent)
                                .disabled(
                                    pending || !session.actions.contains(.submitInput)
                                        || draft.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
                                            .isEmpty
                                        || w.hasRunning)
                        }
                    }
                }.padding(13).background(Color.tintFill, in: RoundedRectangle(cornerRadius: 13))
                    .overlay(RoundedRectangle(cornerRadius: 13).stroke(.quaternary)).padding(12)
            }
        } else {
            ContentUnavailableView("Session unavailable", systemImage: "bubble.left")
        }
    }
}

struct PromptEditor: NSViewRepresentable {
    typealias NSViewType = NSScrollView
    @Binding var value: String
    let submit: () -> Void
    class Input: NSTextView {
        var send: (() -> Void)?
        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            if event.type == .keyDown, event.keyCode == 36 || event.keyCode == 76,
                event.modifierFlags.intersection([.command, .control, .option, .shift]) == .command
            {
                if !event.isARepeat && !hasMarkedText() { send?() }
                return true
            }
            return super.performKeyEquivalent(with: event)
        }
    }
    class Coordinator: NSObject, NSTextViewDelegate {
        var value: Binding<String>
        init(_ value: Binding<String>) { self.value = value }
        func textDidChange(_ notification: Notification) {
            if let view = notification.object as? NSTextView, !view.hasMarkedText() {
                value.wrappedValue = view.string
            }
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator($value) }
    func makeNSView(context: NSViewRepresentableContext<PromptEditor>) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        let input = Input(frame: .zero)
        input.isRichText = false
        input.drawsBackground = false
        input.textColor = .labelColor
        input.font = .systemFont(ofSize: 14)
        input.isHorizontallyResizable = false
        input.isVerticallyResizable = true
        input.autoresizingMask = [.width]
        input.textContainer?.widthTracksTextView = true
        input.isAutomaticQuoteSubstitutionEnabled = false
        input.isAutomaticDashSubstitutionEnabled = false
        input.delegate = context.coordinator
        input.send = submit
        input.string = value
        input.setAccessibilityLabel("Write a message")
        scroll.documentView = input
        DispatchQueue.main.async { input.window?.makeFirstResponder(input) }
        return scroll
    }
    func updateNSView(_ scroll: NSScrollView, context: NSViewRepresentableContext<PromptEditor>) {
        context.coordinator.value = $value
        if let input = scroll.documentView as? Input, !input.hasMarkedText(), input.string != value {
            input.string = value
        }
    }
}
