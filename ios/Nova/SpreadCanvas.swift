import SwiftUI
import UIKit

typealias ElementMutator = (String, (inout Element) -> Void) -> Void

/// Renders one spread (two facing pages + spiral binding). Every item on it is made by the user.
struct SpreadCanvas: View {
    let spread: Spread
    var selectedId: String? = nil
    var interactive = false
    var onSelect: (String) -> Void = { _ in }
    var onMutate: ElementMutator = { _, _ in }
    var onBackgroundTap: () -> Void = {}

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack(alignment: .topLeading) {
                Color(hex: BookLayout.papers[spread.paper % BookLayout.papers.count])
                if interactive {
                    Color.clear.contentShape(Rectangle()).onTapGesture { onBackgroundTap() }
                }
                if !spread.title.isEmpty {
                    Text(spread.title)
                        .font(NF.display(w * 0.06))
                        .foregroundColor(BookLayout.isDark(spread.paper) ? .white : NC.ink)
                        .lineLimit(2).frame(maxWidth: w * 0.42, alignment: .leading)
                        .padding(.leading, w * 0.05).padding(.top, h * 0.05)
                        .allowsHitTesting(false)
                }
                ForEach(spread.elements) { e in
                    ElementView(e: e, w: w, h: h, selected: e.id == selectedId, interactive: interactive,
                                onSelect: onSelect, mutate: onMutate)
                }
                Coils().allowsHitTesting(false)
            }
            .frame(width: w, height: h)
        }
        .aspectRatio(BookLayout.aspect, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct Coils: View {
    var body: some View {
        Canvas { ctx, size in
            let cx = size.width / 2
            let gw = size.width * 0.03
            ctx.fill(Path(CGRect(x: cx - gw, y: 0, width: gw * 2, height: size.height)),
                     with: .linearGradient(Gradient(colors: [.clear, Color.black.opacity(0.16), .clear]),
                                           startPoint: CGPoint(x: cx - gw, y: 0), endPoint: CGPoint(x: cx + gw, y: 0)))
            let n = 18
            for i in 0..<n {
                let y = (CGFloat(i) + 0.5) * size.height / CGFloat(n)
                let cw = size.width * 0.068, ch = size.height * 0.022
                let r = CGRect(x: cx - cw / 2, y: y - ch / 2, width: cw, height: ch)
                ctx.fill(Path(roundedRect: r, cornerRadius: ch / 2), with: .color(Color(hex: 0x202226)))
                let hl = CGRect(x: r.minX + 2, y: r.minY + 1, width: cw * 0.5, height: ch * 0.3)
                ctx.fill(Path(roundedRect: hl, cornerRadius: ch / 4), with: .color(Color.white.opacity(0.25)))
            }
        }
    }
}

struct ElementView: View {
    let e: Element
    let w: CGFloat
    let h: CGFloat
    let selected: Bool
    let interactive: Bool
    let onSelect: (String) -> Void
    let mutate: ElementMutator

    @GestureState private var drag: CGSize = .zero
    @GestureState private var mag: CGFloat = 1
    @GestureState private var rot: Angle = .zero

    private var baseW: CGFloat {
        (e.type == .sticker ? 0.28 : 0.26) * w * CGFloat(e.scale) * mag
    }

    var body: some View {
        let dragG = DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .onChanged { _ in if !selected { onSelect(e.id) } }
            .updating($drag) { v, s, _ in s = v.translation }
            .onEnded { v in
                mutate(e.id) {
                    $0.x = min(max($0.x + Double(v.translation.width / w), 0.02), 0.98)
                    $0.y = min(max($0.y + Double(v.translation.height / h), 0.02), 0.98)
                }
            }
        let magG = MagnificationGesture()
            .updating($mag) { v, s, _ in s = v }
            .onEnded { v in mutate(e.id) { $0.scale = min(max($0.scale * Double(v), 0.3), 4) } }
        let rotG = RotationGesture()
            .updating($rot) { v, s, _ in s = v }
            .onEnded { v in mutate(e.id) { $0.rot += v.degrees } }

        content
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(hex: 0x6C8CFF), lineWidth: 2)
                .opacity(selected && interactive ? 1 : 0))
            .rotationEffect(Angle.degrees(e.rot + rot.degrees))
            .allowsHitTesting(interactive)
            .simultaneousGesture(dragG)
            .simultaneousGesture(magG)
            .simultaneousGesture(rotG)
            .position(x: CGFloat(e.x) * w + drag.width, y: CGFloat(e.y) * h + drag.height)
    }

    @ViewBuilder private var content: some View {
        switch e.type {
        case .photo:
            if e.framed {
                let pad = baseW * 0.07
                PhotoImageView(ref: e.data, fill: true, maxPixel: 600)
                    .frame(width: baseW - pad * 2, height: baseW * 1.18 - pad * 4.1)
                    .clipped()
                    .padding(EdgeInsets(top: pad, leading: pad, bottom: pad * 3.1, trailing: pad))
                    .background(Color(hex: 0xFDFDFB))
                    .shadow(color: .black.opacity(0.25), radius: 4, x: 0, y: 2)
                    .overlay(
                        Rectangle().fill(Color(hex: 0xE2D3B0, opacity: 0.8))
                            .frame(width: baseW * 0.4, height: baseW * 0.1)
                            .rotationEffect(.degrees(-4)).offset(y: -baseW * 0.04),
                        alignment: .top
                    )
            } else {
                PhotoImageView(ref: e.data, fill: true, maxPixel: 600)
                    .frame(width: baseW, height: baseW * 0.85).clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        case .sticker:
            PhotoImageView(ref: e.data, fill: false, maxPixel: 800).frame(width: baseW, height: baseW)
        case .text:
            Text(e.data)
                .font(NF.display(0.055 * w * CGFloat(e.scale) * mag))
                .foregroundColor(Color(hex: BookLayout.inks[e.color % BookLayout.inks.count]))
                .multilineTextAlignment(.center)
                .frame(maxWidth: w * 0.5 * CGFloat(e.scale) * mag)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Renders a spread to a UIImage (iOS 15 compatible; no ImageRenderer).
enum Snapshot {
    static func render(_ spread: Spread, width: CGFloat = 900) -> UIImage? {
        let size = CGSize(width: width, height: width / BookLayout.aspect)
        let host = UIHostingController(rootView: SpreadCanvas(spread: spread).frame(width: size.width, height: size.height))
        host.view.backgroundColor = .clear
        host.view.frame = CGRect(x: -20000, y: 0, width: size.width, height: size.height)
        let window = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.windows.first }.first
        window?.addSubview(host.view)
        host.view.layoutIfNeeded()
        let img = UIGraphicsImageRenderer(size: size).image { _ in
            host.view.drawHierarchy(in: CGRect(origin: .zero, size: size), afterScreenUpdates: true)
        }
        host.view.removeFromSuperview()
        return img
    }
}
