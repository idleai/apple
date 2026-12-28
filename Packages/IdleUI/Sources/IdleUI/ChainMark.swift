import SwiftUI

public struct ChainMark: View {
    public init() {}

    public var body: some View {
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
