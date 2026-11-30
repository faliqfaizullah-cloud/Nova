import SwiftUI
import UIKit

enum NC {
    static let green = Color(hex: 0x0D4A2F)
    static let paper = Color(hex: 0xFAFAFA)
    static let yellow = Color(hex: 0xFDC544)
    static let orange = Color(hex: 0xC4551B)
    static let ink = Color(hex: 0x1A1A1A)
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

enum NF {
    /// Chunky serif wordmark font (built into iOS).
    static func display(_ size: CGFloat) -> Font { .custom("Georgia-Bold", size: size) }
    /// Helvetica-style grotesque (SF).
    static func text(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight) }
}

enum Haptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let note = UINotificationFeedbackGenerator()
    static func tick() { light.impactOccurred() }
    static func confirm() { note.notificationOccurred(.success) }
}

/// Springy squish on press, with a haptic tick.
struct BounceStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.86 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.35), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { pressed in if pressed { Haptics.tick() } }
    }
}

struct BounceButton<Label: View>: View {
    let action: () -> Void
    @ViewBuilder let label: () -> Label
    var body: some View { Button(action: action, label: label).buttonStyle(BounceStyle()) }
}

struct PillButton: View {
    let title: String
    let action: () -> Void
    var body: some View {
        BounceButton(action: action) {
            Text(title)
                .font(NF.text(16, .semibold)).foregroundColor(NC.paper)
                .padding(.horizontal, 26).padding(.vertical, 14)
                .background(Capsule().fill(NC.ink))
        }
    }
}

/// Translucent outlined pill used on the dark Journal screens.
struct ChipPill: View {
    let title: String
    let action: () -> Void
    var body: some View {
        BounceButton(action: action) {
            Text(title)
                .font(NF.text(14, .semibold)).foregroundColor(.white)
                .padding(.horizontal, 16).padding(.vertical, 9)
                .background(Capsule().fill(Color.white.opacity(0.14)))
                .overlay(Capsule().stroke(Color.white.opacity(0.6), lineWidth: 1.5))
        }
    }
}

struct Wordmark: View {
    var size: CGFloat
    var color: Color = NC.ink
    var body: some View { Text("nova").font(NF.display(size)).kerning(-1).foregroundColor(color) }
}

struct CurveShape: Shape {
    func path(in r: CGRect) -> Path {
        let w = r.width
        var p = Path()
        p.move(to: CGPoint(x: w * 0.2, y: w * 0.28))
        p.addCurve(to: CGPoint(x: w * 0.8, y: w * 0.72),
                   control1: CGPoint(x: w * 0.6, y: w * 0.38), control2: CGPoint(x: w * 0.4, y: w * 0.62))
        return p
    }
}

struct NovaLogo: View {
    var d: CGFloat
    var bg: Color
    var body: some View {
        ZStack {
            Circle().fill(NC.ink)
            CurveShape().stroke(bg, style: StrokeStyle(lineWidth: d * 0.09, lineCap: .round))
        }.frame(width: d, height: d)
    }
}

struct ChevronShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: r.height))
        p.addLine(to: CGPoint(x: r.width / 2, y: 0))
        p.addLine(to: CGPoint(x: r.width, y: r.height))
        return p
    }
}

/// The "^" above the button, bobbing forever.
struct BobbingChevron: View {
    var color: Color = NC.ink
    @State private var up = false
    var body: some View {
        ChevronShape()
            .stroke(color, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            .frame(width: 26, height: 14)
            .offset(y: up ? -9 : 0)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.65).repeatForever(autoreverses: true)) { up = true }
            }
    }
}

/// Uppercase grotesque headline; words wrapped in *asterisks* become italic.
struct Headline: View {
    let text: String
    let size: CGFloat
    var body: some View {
        let parts = text.components(separatedBy: "*")
        let combined = parts.enumerated().reduce(Text("")) { acc, item in
            acc + (item.offset % 2 == 1 ? Text(item.element).italic() : Text(item.element))
        }
        return combined.font(NF.text(size)).foregroundColor(NC.ink).multilineTextAlignment(.center)
    }
}

struct NovaCard<Content: View>: View {
    let color: Color
    @ViewBuilder var content: () -> Content
    var body: some View {
        ZStack { color; content() }
            .clipShape(RoundedRectangle(cornerRadius: 48, style: .continuous))
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// Multi-line text prompt overlay (iOS 15 has no alert text fields).
struct TextPrompt: View {
    let title: String
    let initial: String
    let onDone: (String?) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea().onTapGesture { onDone(nil) }
            VStack(spacing: 12) {
                Text(title).font(NF.text(14, .semibold)).foregroundColor(NC.ink.opacity(0.6))
                TextEditor(text: $text)
                    .font(NF.text(22)).foregroundColor(NC.ink)
                    .frame(height: 110).focused($focused)
                HStack(spacing: 10) {
                    PillButton(title: "Cancel") { onDone(nil) }
                    PillButton(title: "OK") { onDone(text) }
                }
            }
            .padding(20)
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(NC.paper))
            .padding(24)
        }
        .onAppear {
            text = initial
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { focused = true }
        }
    }
}
