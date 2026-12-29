import IdleKit
import SwiftUI

struct WorkBoard: View {
    @EnvironmentObject var w: Workspace
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(w.issuesOnly ? "Open failures" : "Delivery board").font(.title.bold())
            Text("Recorded turns by outcome").foregroundStyle(.secondary)
            ScrollView {
                HStack(alignment: .top) {
                    ForEach(
                        w.issuesOnly ? ["Failed"] : ["Pending", "Failed", "Succeeded", "Cancelled"], id: \.self
                    ) { status in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(status).font(.headline)
                            let prompts = w.sessions.flatMap { w.prompts($0.session.id) }.filter {
                                (w.answer($0)?.status ?? "Pending") == status
                            }
                            if prompts.isEmpty { Text("No turns").foregroundStyle(.secondary) }
                            ForEach(prompts, id: \.input) { p in
                                Button {
                                    w.select(p.input.sessionId)
                                } label: {
                                    Text(p.text ?? "Recorded turn").lineLimit(5)
                                        .frame(maxWidth: .infinity, alignment: .leading).padding(12).background(
                                            Color.tintFill, in: RoundedRectangle(cornerRadius: 8))
                                }.buttonStyle(.plain)
                            }
                        }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(
                            Color.tintFill, in: RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
        }.padding(20)
    }
}
