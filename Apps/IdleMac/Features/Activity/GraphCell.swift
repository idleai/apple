import IdleKit
import SwiftUI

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
