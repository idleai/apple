import IdleKit
import SwiftUI

struct FieldSheet: View {
    @EnvironmentObject var w: Workspace
    let field: FieldEdit
    @State private var text = ""
    @State private var message = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Edit \(field.label)").font(.title2.bold())
            Text(field.path).foregroundStyle(.secondary)
            TextEditor(text: $text).font(.body).padding(8).frame(height: 155).background(
                Color.surface, in: RoundedRectangle(cornerRadius: 8))
            if !message.isEmpty { Text(message).foregroundStyle(.orange) }
            HStack {
                Button("Cancel") { w.panel = nil }.keyboardShortcut(.cancelAction)
                Spacer()
                Button("Update draft") {
                    guard let doc = w.selected, doc.path == field.path else { return }
                    do {
                        w.changeSource(try field.replacing(with: text), for: doc)
                        w.selectedStep = nil
                        w.panel = nil
                    } catch { message = error.localizedDescription }
                }.keyboardShortcut(.defaultAction).disabled(
                    text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || text == field.value)
            }
        }.padding(22).frame(width: 500).onAppear { text = field.value }
    }
}

struct Routes: View {
    @EnvironmentObject var w: Workspace
    let doc: SpecFile
    let flow: Flow
    var body: some View {
        ForEach(doc.platforms.keys.sorted(), id: \.self) { platform in
            let path =
                (doc.path.split(separator: "/").dropLast().map(String.init) + [doc.platforms[platform] ?? ""])
                .joined(separator: "/")
            if let file = w.docs.first(where: { $0.id == path }) {
                ForEach(file.routes.filter { $0.implements.contains(flow.id) }) { route in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(platform == "macos" ? "macOS" : platform).font(.caption.bold()).foregroundStyle(
                            .secondary)
                        Text(route.title).font(.headline)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(Array(route.visits.enumerated()), id: \.offset) { index, name in
                                    if index > 0 {
                                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(
                                            .tertiary)
                                    }
                                    Button("\(index+1)  \(name)") { w.showScreen(name, in: file) }
                                }
                            }.padding(.vertical, 3)
                        }
                    }.padding(14).background(Color.tintFill, in: RoundedRectangle(cornerRadius: 10))
                }
            }
        }
    }
}

struct ScreenSheet: View {
    @EnvironmentObject var w: Workspace
    let screen: ScreenInfo
    @State private var link = ""
    @State private var image: NSImage?
    @State private var message = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(screen.title).font(.title2.bold())
                Spacer()
                if !screen.links.isEmpty {
                    Picker("Reference", selection: $link) {
                        ForEach(screen.links, id: \.self) { item in
                            Text((item as NSString).lastPathComponent).tag(item)
                        }
                    }.labelsHidden().fixedSize()
                }
                Button("Done") { w.panel = nil }.keyboardShortcut(.cancelAction)
            }
            Text(screen.intent)
            if !screen.state.isEmpty { Text(screen.state).foregroundStyle(.secondary) }
            if let image {
                Image(nsImage: image).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 10))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text(message).foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if !screen.controls.isEmpty {
                Text("Controls").font(.headline)
                ScrollView {
                    Text(screen.controls.joined(separator: "   ·   ")).textSelection(.enabled).frame(
                        maxWidth: .infinity, alignment: .leading)
                }.frame(maxHeight: 62)
            }
        }.padding(20).frame(minWidth: 610, idealWidth: 970, minHeight: 440, idealHeight: 660)
            .onAppear {
                link = screen.links.first ?? ""
                if link.isEmpty { message = "This screen has no local image." }
            }
            .onChange(of: link) { _, name in load(name) }
    }
    func load(_ name: String) {
        image = nil
        message = "The referenced image is unavailable."
        guard let folder = w.folder, !name.hasPrefix("/"), !name.split(separator: "/").contains("..") else {
            return
        }
        let base = folder.appendingPathComponent(w.platformFile).deletingLastPathComponent()
        let file = base.appendingPathComponent(name).standardizedFileURL.resolvingSymlinksInPath()
        guard file.path.hasPrefix(folder.path + "/"),
            let info = try? file.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
            info.isRegularFile == true, let size = info.fileSize, size < 16 * 1024 * 1024,
            let bytes = try? Data(contentsOf: file), bytes.starts(with: [137, 80, 78, 71, 13, 10, 26, 10])
        else { return }
        image = NSImage(data: bytes)
    }
}
