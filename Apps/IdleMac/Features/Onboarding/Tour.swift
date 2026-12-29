import SwiftUI

struct Tour: View {
    @EnvironmentObject var w: Workspace
    @State private var phase = 0
    @State private var counts = false
    @State private var inspect = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Button("‹  Welcome") { w.tour = false }.buttonStyle(.link)
                Label("EditChain  /  Offline example  /  Revision \(counts ? 2 : 1)", systemImage: "book")
                    .foregroundStyle(.secondary)
                Text("Collapse a turn").font(.largeTitle.bold())
                Text("Keep the first and last steps visible in their original order.").font(.title3)
                HStack(spacing: 18) {
                    ForEach([4, 100], id: \.self) { total in
                        VStack(alignment: .leading, spacing: 14) {
                            HStack {
                                Text("\(total) steps").font(.headline)
                                Spacer()
                                Image(systemName: phase == 3 ? "xmark.circle" : "checkmark.circle")
                                    .foregroundColor(phase == 3 ? .red : .green)
                            }
                            Label("Inspect the request", systemImage: "circle.fill")
                            Text(counts ? " ···   \(total-2) hidden steps" : " ···").foregroundStyle(.secondary)
                            Label(
                                phase == 3 ? "Missing final step" : "Report the result",
                                systemImage: phase == 3 ? "xmark.circle" : "circle.fill"
                            )
                            .foregroundColor(phase == 3 ? .red : .primary)
                        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(
                            Color.tintFill, in: RoundedRectangle(cornerRadius: 12))
                    }
                }
                DisclosureGroup("View 3 agent steps", isExpanded: $inspect) {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Inspect the first and last recorded events.", systemImage: "magnifyingglass")
                        Label(
                            counts ? "Render the boundaries and hidden count." : "Render the two boundaries.",
                            systemImage: "chevron.left.forwardslash.chevron.right")
                        Label(
                            phase == 3 ? "The exit row check failed." : "All \(counts ? 4 : 2) checks passed.",
                            systemImage: "checklist")
                    }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                }
                Divider()
                switch phase {
                case 0:
                    Text("Both turns pass. Can you tell how much work was hidden?").font(.headline)
                    Button("Review suggestion") { phase = 1 }.buttonStyle(.borderedProminent)
                case 1:
                    Text("Watchdog suggests showing the number of hidden steps. Add checks for both counts?").font(
                        .headline)
                    HStack {
                        Button("Keep original goal") { phase = 2 }
                        Button("Approve and rebuild") {
                            counts = true
                            phase = 2
                        }.buttonStyle(.borderedProminent)
                    }
                case 2:
                    Text(
                        counts
                            ? "Revision 2 now covers both counts."
                            : "The two original checks still define the goal.")
                    Button("Simulate a regression") { phase = 3 }
                case 3:
                    Text("The viewer dropped the last step. The recorded result is still intact.").foregroundStyle(
                        .orange)
                    Button("Run example repair") { phase = 4 }.buttonStyle(.borderedProminent)
                default:
                    Label(
                        "The exit row is back. All \(counts ? 4 : 2) checks pass at the same revision.",
                        systemImage: "checkmark.circle.fill"
                    ).foregroundStyle(.green)
                    HStack {
                        Button("Replay") {
                            phase = 0
                            counts = false
                            inspect = false
                        }
                        Button("Start with a goal") { w.choose(goal: true) }.buttonStyle(.borderedProminent)
                    }
                }
            }.frame(maxWidth: 610, alignment: .leading).padding(36).frame(maxWidth: .infinity)
        }
    }
}
