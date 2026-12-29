import IdleKit
import SwiftUI

struct Switcher: View {
    @EnvironmentObject var w: Workspace
    @State private var search = ""
    @State private var selection: String?
    var paths: [String] {
        Array(NSOrderedSet(array: w.worktrees + w.recent)).compactMap { $0 as? String }.filter {
            search.isEmpty || $0.localizedCaseInsensitiveContains(search)
                || w.branches[$0]?.localizedCaseInsensitiveContains(search) == true
        }
    }
    func move(_ delta: Int) {
        let results = paths
        guard !results.isEmpty else {
            selection = nil
            return
        }
        let i = selection.flatMap { results.firstIndex(of: $0) } ?? (delta > 0 ? -1 : results.count)
        selection = results[min(results.count - 1, max(0, i + delta))]
    }
    func openSelection() {
        guard let selection, paths.contains(selection), !w.busy else { return }
        w.open(URL(fileURLWithPath: selection))
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Workspaces and worktrees").font(.title2.bold())
            TextField("Filter by branch, name or path", text: $search).textFieldStyle(.roundedBorder)
                .onChange(of: search) { _, _ in selection = paths.first }
                .onSubmit { openSelection() }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 3) {
                        if paths.isEmpty {
                            Text("No matching folders or branches").foregroundStyle(.secondary).padding()
                        }
                        ForEach(paths, id: \.self) { path in
                            Button {
                                selection = path
                            } label: {
                                HStack {
                                    Image(
                                        systemName: w.worktrees.contains(path) ? "arrow.triangle.branch" : "folder"
                                    )
                                    VStack(alignment: .leading, spacing: 3) {
                                        if let branch = w.branches[path] { Text(branch).font(.headline) }
                                        Text(path).lineLimit(1).truncationMode(.middle)
                                    }
                                    Spacer()
                                    if path == w.folder?.path { Image(systemName: "checkmark") }
                                }.padding(8).contentShape(Rectangle())
                                    .background(
                                        selection == path ? Color.accentColor.opacity(0.20) : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 7))
                            }.buttonStyle(.plain).accessibilityLabel(path)
                                .accessibilityAddTraits(selection == path ? .isSelected : [])
                                .simultaneousGesture(
                                    TapGesture(count: 2).onEnded {
                                        selection = path
                                        openSelection()
                                    }
                                ).id(path)
                        }
                    }.padding(4)
                }.onChange(of: selection) { _, item in if let item { proxy.scrollTo(item) } }
            }.frame(height: 230)
            HStack {
                Button("Open Folder…") {
                    w.panel = nil
                    DispatchQueue.main.async { w.choose() }
                }
                Spacer()
                Button("Cancel") { w.panel = nil }.keyboardShortcut(.cancelAction)
                Button("Open") { openSelection() }.keyboardShortcut(.defaultAction)
                    .disabled(selection == nil || !paths.contains(selection ?? ""))
            }
        }.padding(22).frame(width: 560)
            .onKeyPress(.downArrow) {
                move(1)
                return .handled
            }
            .onKeyPress(.upArrow) {
                move(-1)
                return .handled
            }
    }
}
