import SwiftUI

private let vineDark = Color(hex: 0x0A3220)
private let leafMid = Color(hex: 0x145A38)
private let leafLight = Color(hex: 0x2A7A50)
private let flowerColors: [Color] = [
    Color(hex: 0xF08A9A), Color(hex: 0x6CC8F2), Color(hex: 0xF6D44C),
    Color(hex: 0xA67BD8), Color(hex: 0xEA6E3C), Color(hex: 0x86D6C6)
]

/// Dark green backdrop, faint leaf pattern and vines down both outer borders.
struct FloralBackdrop: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(NC.green))
            drawPattern(ctx, size)
            drawVines(ctx, size)
        }
    }
}

/// Vines only (drawn over the card edges). Never intercepts touches.
struct FloralVines: View {
    var body: some View {
        Canvas { ctx, size in drawVines(ctx, size) }.allowsHitTesting(false)
    }
}

private func rnd(_ g: inout SeededRNG) -> CGFloat { CGFloat(Double(g.next() % 10000) / 10000.0) }
private func rndInt(_ g: inout SeededRNG, _ lo: Int, _ hi: Int) -> Int { lo + Int(g.next() % UInt64(hi - lo)) }

private func drawLeaf(_ ctx: GraphicsContext, x: CGFloat, y: CGFloat, deg: Double, len: CGFloat, wid: CGFloat, color: Color) {
    var c = ctx
    c.translateBy(x: x, y: y)
    c.rotate(by: .degrees(deg))
    var p = Path()
    p.move(to: .zero)
    p.addQuadCurve(to: CGPoint(x: len, y: 0), control: CGPoint(x: len / 2, y: -wid))
    p.addQuadCurve(to: .zero, control: CGPoint(x: len / 2, y: wid))
    p.closeSubpath()
    c.fill(p, with: .color(color))
}

private func drawFlower(_ ctx: GraphicsContext, center: CGPoint, r: CGFloat, color: Color, rot: CGFloat) {
    for k in 0..<5 {
        let a = rot + CGFloat(k) * (2 * .pi / 5)
        let pc = CGPoint(x: center.x + cos(a) * r * 0.55, y: center.y + sin(a) * r * 0.55)
        let rect = CGRect(x: pc.x - r * 0.48, y: pc.y - r * 0.48, width: r * 0.96, height: r * 0.96)
        ctx.fill(Path(ellipseIn: rect), with: .color(color))
        ctx.stroke(Path(ellipseIn: rect), with: .color(vineDark), lineWidth: 1.1)
    }
    let cr = CGRect(x: center.x - r * 0.3, y: center.y - r * 0.3, width: r * 0.6, height: r * 0.6)
    ctx.fill(Path(ellipseIn: cr), with: .color(Color(hex: 0xF6D44C)))
    ctx.stroke(Path(ellipseIn: cr), with: .color(vineDark), lineWidth: 1)
}

private func drawCurl(_ ctx: GraphicsContext, c: CGPoint, r0: CGFloat, start: CGFloat, dir: CGFloat) {
    var path = Path()
    let n = 36
    for k in 0...n {
        let t = CGFloat(k) / CGFloat(n)
        let r = r0 * (1 - 0.8 * t)
        let a = start + dir * t * (2.4 * .pi)
        let pt = CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
        if k == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
    }
    ctx.stroke(path, with: .color(vineDark), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
}

private func drawPattern(_ ctx: GraphicsContext, _ size: CGSize) {
    var g = SeededRNG(s: 3)
    for _ in 0..<46 {
        drawLeaf(ctx, x: rnd(&g) * size.width, y: rnd(&g) * size.height, deg: Double(rnd(&g)) * 360,
                 len: CGFloat(rndInt(&g, 16, 30)), wid: 6, color: leafLight.opacity(0.22))
    }
    for _ in 0..<16 {
        let r = CGFloat(rndInt(&g, 2, 5))
        let c = CGPoint(x: rnd(&g) * size.width, y: rnd(&g) * size.height)
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(leafLight.opacity(0.18)))
    }
}

private func drawVines(_ ctx: GraphicsContext, _ size: CGSize) {
    let w = size.width, h = size.height
    for side in 0...1 {
        let inward: CGFloat = side == 0 ? 1 : -1
        let edge: CGFloat = side == 0 ? 0 : w
        let phase = CGFloat(side) * 1.7
        var g = SeededRNG(s: UInt64(11 + side * 5))
        func vx(_ y: CGFloat) -> CGFloat { edge + inward * (16 + 14 * sin(y / 110 + phase)) }
        func slope(_ y: CGFloat) -> CGFloat { inward * 14 * cos(y / 110 + phase) / 110 }

        var stem = Path()
        var y: CGFloat = -20
        stem.move(to: CGPoint(x: vx(y), y: y))
        while y < h + 20 { y += 8; stem.addLine(to: CGPoint(x: vx(y), y: y)) }
        ctx.stroke(stem, with: .color(vineDark), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))

        var ly: CGFloat = 10
        var i = 0
        while ly < h {
            let base = Double(atan2(1, slope(ly))) * 180 / Double.pi
            let sgn: Double = i % 2 == 0 ? 1 : -1
            let col: Color = i % 3 == 0 ? vineDark : (i % 3 == 1 ? leafMid : leafLight)
            drawLeaf(ctx, x: vx(ly), y: ly, deg: base + sgn * Double(rndInt(&g, 50, 70)),
                     len: CGFloat(rndInt(&g, 20, 28)), wid: 8, color: col)
            ly += CGFloat(rndInt(&g, 30, 46))
            i += 1
        }

        for (idx, f) in [0.22, 0.52, 0.82].enumerated() {
            let cy = h * CGFloat(f)
            drawCurl(ctx, c: CGPoint(x: vx(cy) + inward * 14, y: cy), r0: 13,
                     start: side == 0 ? .pi : 0, dir: (idx + side) % 2 == 0 ? 1 : -1)
        }

        for k in 0..<8 {
            let fy = h * (0.06 + 0.115 * CGFloat(k)) + CGFloat(rndInt(&g, -14, 14))
            let fx = vx(fy) + inward * CGFloat(rndInt(&g, 10, 36))
            var stemP = Path()
            stemP.move(to: CGPoint(x: vx(fy), y: fy)); stemP.addLine(to: CGPoint(x: fx, y: fy))
            ctx.stroke(stemP, with: .color(vineDark), lineWidth: 1.6)
            drawFlower(ctx, center: CGPoint(x: fx, y: fy), r: CGFloat(rndInt(&g, 9, 16)),
                       color: flowerColors[(k + side * 2) % flowerColors.count], rot: rnd(&g) * 6)
        }
    }
}
