import SwiftUI

private struct Half: View {
    let spread: Spread
    let right: Bool
    let fullW: CGFloat
    let fullH: CGFloat
    var body: some View {
        SpreadCanvas(spread: spread)
            .frame(width: fullW, height: fullH)
            .frame(width: fullW / 2, height: fullH, alignment: right ? .trailing : .leading)
            .clipped()
    }
}

/// The book itself. `p` is the page position (0...n-1); because this view is Animatable,
/// SwiftUI feeds it every in-between value while the page springs, so the flip is drawn frame by frame.
struct FlipBook: View, Animatable {
    var p: Double
    let spreads: [Spread]
    let fullW: CGFloat
    let fullH: CGFloat

    var animatableData: Double {
        get { p }
        set { p = newValue }
    }

    var body: some View {
        let n = spreads.count
        let base = min(max(Int(floor(p)), 0), max(0, n - 1))
        let f = CGFloat(p - Double(base))
        let flipping = f > 0.002 && base < n - 1

        ZStack(alignment: .topLeading) {
            // paper stack under the book
            RoundedRectangle(cornerRadius: 18).fill(Color(hex: 0xCFC6B4))
                .frame(width: fullW, height: fullH).offset(y: 7)
            RoundedRectangle(cornerRadius: 18).fill(Color(hex: 0xE6DECD))
                .frame(width: fullW, height: fullH).offset(y: 3.5)
                .shadow(color: .black.opacity(0.35), radius: 14, x: 0, y: 8)

            if !flipping {
                if spreads.indices.contains(base) {
                    SpreadCanvas(spread: spreads[base]).frame(width: fullW, height: fullH)
                }
            } else {
                let cur = spreads[base]
                let nxt = spreads[base + 1]
                let shade = sin(Double.pi * Double(f))
                // staying left page + page revealed under the leaf
                HStack(spacing: 0) {
                    Half(spread: cur, right: false, fullW: fullW, fullH: fullH)
                    Half(spread: nxt, right: true, fullW: fullW, fullH: fullH)
                        .overlay(Color.black.opacity(0.30 * shade))
                }
                // the leaf, hinged on the spine
                ZStack {
                    Half(spread: cur, right: true, fullW: fullW, fullH: fullH)
                        .opacity(f < 0.5 ? 1 : 0)
                    Half(spread: nxt, right: false, fullW: fullW, fullH: fullH)
                        .scaleEffect(x: -1, y: 1)
                        .opacity(f >= 0.5 ? 1 : 0)
                    Color.black.opacity(0.38 * shade)
                }
                .frame(width: fullW / 2, height: fullH)
                .rotation3DEffect(.degrees(-180 * Double(f)), axis: (x: 0, y: 1, z: 0),
                                  anchor: .leading, perspective: 0.45)
                .offset(x: fullW / 2)
            }
        }
        .frame(width: fullW, height: fullH, alignment: .topLeading)
    }
}

/// Drag a page across the spine to turn it, tap an edge to turn, tap the middle to edit.
struct BookFlipView: View {
    let spreads: [Spread]
    @Binding var index: Int
    let onOpen: (Spread) -> Void

    @State private var p: Double
    @State private var dragStart: Double?
    @State private var moved = false
    @State private var played = false

    init(spreads: [Spread], index: Binding<Int>, onOpen: @escaping (Spread) -> Void) {
        self.spreads = spreads
        self._index = index
        self.onOpen = onOpen
        self._p = State(initialValue: Double(index.wrappedValue))
    }

    private func go(to target: Int) {
        let t = min(max(target, 0), max(0, spreads.count - 1))
        withAnimation(.spring(response: 0.55, dampingFraction: 0.75)) { p = Double(t) }
        index = t
    }

    var body: some View {
        GeometryReader { geo in
            let a = geo.size.width - 32
            let b = (geo.size.height - 12) * BookLayout.aspect
            let fullW = max(100, min(a, b))
            let fullH = fullW / BookLayout.aspect
            let maxP = Double(max(0, spreads.count - 1))

            FlipBook(p: p, spreads: spreads, fullW: fullW, fullH: fullH)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { v in
                            if dragStart == nil { dragStart = p; played = false; moved = false }
                            if abs(v.translation.width) > 8 { moved = true }
                            if moved, let s = dragStart {
                                let np = min(max(s - Double(v.translation.width / (fullW / 2 * 1.4)), 0), maxP)
                                p = np
                                if !played && abs(np - s) > 0.06 {
                                    played = true
                                    PaperSound.shared.play(); Haptics.tick()
                                }
                            }
                        }
                        .onEnded { v in
                            defer { dragStart = nil; moved = false }
                            guard let s = dragStart else { return }
                            if !moved {
                                let x = v.location.x / fullW
                                let cur = Int(p.rounded())
                                if x < 0.16 { PaperSound.shared.play(); Haptics.tick(); go(to: cur - 1) }
                                else if x > 0.84 { PaperSound.shared.play(); Haptics.tick(); go(to: cur + 1) }
                                else if spreads.indices.contains(cur) { onOpen(spreads[cur]) }
                                return
                            }
                            let bs = Int(floor(p))
                            let frac = p - Double(bs)
                            let momentum = v.predictedEndTranslation.width - v.translation.width
                            var target = Int(p.rounded())
                            if momentum < -40 || v.translation.width < -30 && momentum <= 0 { target = frac > 0.12 ? bs + 1 : bs }
                            else if momentum > 40 || v.translation.width > 30 && momentum >= 0 { target = frac < 0.88 ? bs : bs + 1 }
                            let startIdx = Int(s.rounded())
                            if target != startIdx && !played { PaperSound.shared.play() }
                            go(to: target)
                            if target != startIdx { Haptics.confirm() }
                        }
                )
                .frame(width: geo.size.width, height: geo.size.height)
        }
        .onChange(of: index) { new in
            if abs(p - Double(new)) > 0.01 { PaperSound.shared.play(); Haptics.tick(); go(to: new) }
        }
        .onChange(of: spreads.count) { _ in
            let m = Double(max(0, spreads.count - 1))
            if p > m { p = m }
        }
    }
}
