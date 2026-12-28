import SwiftUI

struct ChainMark: View {
    var body: some View {
        Canvas { c, size in
            c.translateBy(x: size.width / 2, y: size.height / 2)
            let inks: [Color] = [.purple, .blue, .mint]
            for side in [-1.0, 1.0] {
                for lane in -1...1 {
                    let y = Double(lane) * 26
                    let ink = inks[lane + 1]
                    var route = Path()
                    route.move(to: .zero)
                    route.addLine(to: CGPoint(x: 42 * side, y: 0))
                    route.addCurve(
                        to: CGPoint(x: 96 * side, y: y), control1: CGPoint(x: 66 * side, y: 0),
                        control2: CGPoint(x: 65 * side, y: y))
                    route.addLine(to: CGPoint(x: 245 * side, y: y))
                    c.stroke(
                        route,
                        with: .linearGradient(
                            Gradient(colors: [.blue, ink, ink.opacity(0)]), startPoint: .zero,
                            endPoint: CGPoint(x: 245 * side, y: 0)), lineWidth: 1.2)
                    let x: CGFloat = side * CGFloat([139, 183, 116][lane + 1])
                    c.fill(Path(ellipseIn: CGRect(x: x - 3, y: y - 3, width: 6, height: 6)), with: .color(ink))
                    c.stroke(
                        Path(ellipseIn: CGRect(x: x + side * 27 - 3, y: y - 3, width: 6, height: 6)),
                        with: .color(ink.opacity(0.7)), lineWidth: 1.3)
                }
            }
            for radius: CGFloat in [35, 24, 16, 10] {
                let circle = Path(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2))
                c.fill(circle, with: .color(Color.blue.opacity(radius == 10 ? 1 : 0.13)))
                if radius == 16 { c.stroke(circle, with: .color(.cyan), lineWidth: 1.6) }
            }
        }.frame(width: 500, height: 76).accessibilityHidden(true)
    }
}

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
