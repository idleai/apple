import IdleKit
import SwiftUI

struct CodeDocument: View {
    let name, text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).font(.headline).padding(12).lineLimit(1).truncationMode(.middle)
            Divider()
            ScrollView([.horizontal, .vertical]) {
                Text(verbatim: text).font(.system(size: 12, design: .monospaced)).textSelection(.enabled)
                    .fixedSize().padding(14)
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(Color.surface)
        }.frame(minWidth: 220)
    }
}

struct PreviewSheet: View {
    @EnvironmentObject var w: Workspace
    @State private var index = 0
    var body: some View {
        VStack {
            HStack {
                if w.preview.count > 1 {
                    Picker("Document", selection: $index) {
                        ForEach(w.preview.indices, id: \.self) { i in Text(w.preview[i].name).tag(i) }
                    }.pickerStyle(.segmented)
                }
                Spacer()
                Button("Done") { w.panel = nil }.keyboardShortcut(.cancelAction)
            }
            if w.preview.indices.contains(index) {
                CodeDocument(name: w.preview[index].name, text: w.preview[index].text)
            }
        }.padding(16).frame(minWidth: 610, idealWidth: 910, minHeight: 430, idealHeight: 630)
    }
}
