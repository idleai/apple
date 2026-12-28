import IdleUI
import SwiftUI

struct Welcome: View {
    @EnvironmentObject var w: Workspace
    let rows = [
        (
            "book", "Your goal becomes a living spec",
            "Describe one outcome. Idle turns it into steps and checks that every agent can follow."
        ),
        (
            "point.3.connected.trianglepath.dotted", "Try Watchdog in the example",
            "See how a build, a failed check and a repair can build on each other across sessions."
        ),
        (
            "arrow.triangle.2.circlepath", "Your product keeps evolving",
            "Review what changed and decide which suggestions belong in the spec."
        ),
    ]
    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    ChainMark().padding(.bottom, 8)
                    Text("I’m idle.").font(.system(size: 42, weight: .bold, design: .rounded)).tracking(-1.7)
                    Text(
                        "Tell me what you want to build. Keep the goal,\nagent conversations and changes together."
                    )
                    .font(.system(size: 17)).multilineTextAlignment(.center).foregroundStyle(.secondary)
                    .lineSpacing(3).padding(.top, 7)
                    VStack(alignment: .leading, spacing: 22) {
                        ForEach(rows.indices, id: \.self) { index in
                            let row = rows[index]
                            HStack(alignment: .top, spacing: 14) {
                                Image(systemName: row.0).font(.system(size: 16, weight: .medium)).foregroundStyle(
                                    [Color.blue, .purple, .mint][index]
                                )
                                .frame(width: 36, height: 36).background(Color.tintFill, in: Circle())
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(row.1).font(.system(size: 15, weight: .semibold))
                                    Text(row.2).font(.system(size: 13)).lineSpacing(3).foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }.frame(width: 456).padding(.vertical, 34)
                    HStack(spacing: 12) {
                        Button {
                            w.tour = true
                        } label: {
                            Label("See how it works", systemImage: "play")
                        }
                        Button("Start with a goal") { w.choose(goal: true) }.buttonStyle(.borderedProminent)
                            .keyboardShortcut(.defaultAction)
                    }.controlSize(.large)
                    Text("Try the example offline. Watchdog stays idle.").font(.caption).foregroundStyle(
                        .secondary
                    ).padding(.top, 14)
                }.padding(.vertical, 22).frame(maxWidth: .infinity).frame(minHeight: proxy.size.height)
            }
        }
    }
}
