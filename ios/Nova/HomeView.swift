import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: Store
    @Binding var showBook: Bool
    @State private var page = 0
    @State private var shown = [false, false, false]
    @State private var editing: Entry?
    @State private var isNew = false

    private var notes: [Entry] { store.entries.filter { $0.type == .note } }
    private var journal: [Entry] { store.entries.filter { $0.type == .journal } }
    private var photos: [(Entry, String)] { store.entries.flatMap { e in e.photos.map { (e, $0) } } }
    private var hero: String? { photos.map { $0.1 }.first { PhotoRef.isCut($0) } }

    private func cardScale(_ i: Int) -> CGFloat { (shown[i] ? 1 : 0.6) * (page == i ? 1 : 0.92) }
    private func open(_ e: Entry) { isNew = false; editing = e }
    private func create(_ t: EntryType) { isNew = true; editing = Entry(type: t) }

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                TabView(selection: $page) {
                    notesCard.padding(.horizontal, 36).scaleEffect(cardScale(0)).opacity(shown[0] ? 1 : 0)
                        .animation(.spring(response: 0.55, dampingFraction: 0.6), value: cardScale(0)).tag(0)
                    journalCard.padding(.horizontal, 36).scaleEffect(cardScale(1)).opacity(shown[1] ? 1 : 0)
                        .animation(.spring(response: 0.55, dampingFraction: 0.6), value: cardScale(1)).tag(1)
                    photosCard.padding(.horizontal, 36).scaleEffect(cardScale(2)).opacity(shown[2] ? 1 : 0)
                        .animation(.spring(response: 0.55, dampingFraction: 0.6), value: cardScale(2)).tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .padding(.vertical, 12)
                .onChange(of: page) { _ in Haptics.tick() }

                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { i in
                        Capsule()
                            .fill(i == page ? NC.yellow : NC.paper.opacity(0.35))
                            .frame(width: i == page ? 28 : 8, height: 8)
                            .animation(.spring(response: 0.4, dampingFraction: 0.45), value: page)
                    }
                }

                Button { Haptics.confirm(); showBook = true } label: {
                    HStack(spacing: 8) {
                        BobbingChevron(color: NC.paper.opacity(0.8))
                        Text("SWIPE UP · JOURNAL").font(NF.text(12, .semibold)).foregroundColor(NC.paper.opacity(0.8))
                    }.padding(.vertical, 12)
                }.buttonStyle(BounceStyle())
            }
            .contentShape(Rectangle())
            .simultaneousGesture(
                DragGesture(minimumDistance: 40).onEnded { v in
                    let fromEdgeZone = v.startLocation.y > geo.size.height * 0.6 || v.startLocation.y < geo.size.height * 0.22
                    if fromEdgeZone && v.translation.height < -90 && abs(v.translation.height) > abs(v.translation.width) * 1.5 {
                        Haptics.confirm(); showBook = true
                    }
                }
            )
        }
        .onAppear {
            for i in 0..<3 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12 * Double(i)) { shown[i] = true }
            }
        }
        .fullScreenCover(item: $editing) { e in EntryEditor(entry: e, isNew: isNew) }
    }

    // MARK: cards
    private var notesCard: some View {
        NovaCard(color: NC.paper) {
            VStack(spacing: 0) {
                Wordmark(size: 72)
                if let h = hero {
                    Showcase(ref: h).frame(height: 150).padding(.top, 8)
                }
                EntryList(items: notes, empty: "NO NOTES YET", onOpen: open).padding(.top, 14)
                Headline(text: "MEET YOUR\nNOTES", size: 24).padding(.top, 10)
                BobbingChevron().padding(.top, 14)
                PillButton(title: "New Note") { create(.note) }.padding(.top, 6)
            }
            .padding(.horizontal, 22).padding(.vertical, 30)
        }
    }

    private var journalCard: some View {
        JournalCard(items: journal, onOpen: open, onNew: { create(.journal) })
    }

    private var photosCard: some View {
        NovaCard(color: NC.orange) {
            VStack(spacing: 0) {
                Wordmark(size: 38)
                Headline(text: "EVERY *MOMENT*\nKEPT IN *FRAME*", size: 27).padding(.top, 6)
                ZStack {
                    RoundedRectangle(cornerRadius: 16).fill(NC.ink.opacity(0.12))
                    if photos.isEmpty {
                        Text("NO PHOTOS YET").font(NF.text(15, .medium)).foregroundColor(NC.ink)
                    } else {
                        ScrollView(showsIndicators: false) {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                                ForEach(Array(photos.enumerated()), id: \.offset) { _, item in
                                    BounceButton(action: { open(item.0) }) {
                                        Color.clear.aspectRatio(1, contentMode: .fit)
                                            .overlay(PhotoImageView(ref: item.1, fill: true, maxPixel: 500))
                                            .clipped()
                                    }
                                }
                            }
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding(.top, 14)
                BobbingChevron().padding(.top, 14)
                PillButton(title: "Add Photo") { create(.photo) }.padding(.top, 6)
            }
            .padding(.horizontal, 16).padding(.vertical, 28)
        }
    }
}

struct JournalCard: View {
    let items: [Entry]
    let onOpen: (Entry) -> Void
    let onNew: () -> Void
    @State private var glow = false
    @State private var float = false

    var body: some View {
        NovaCard(color: NC.yellow) {
            // tagline breathes from faint to bold (full strength when empty)
            Text("LET THE\nDAY\nSETTLE\nINTO\nWORDS")
                .font(NF.text(68, .bold)).multilineTextAlignment(.center).lineSpacing(-4)
                .foregroundColor(NC.ink.opacity(glow ? (items.isEmpty ? 1 : 0.2) : 0.06))
            VStack(spacing: 0) {
                NovaLogo(d: 64, bg: NC.yellow)
                EntryList(items: items, empty: "", onOpen: onOpen).padding(.top, 16)
                BobbingChevron().padding(.top, 14)
                PillButton(title: "New Entry", action: onNew).padding(.top, 6)
                Wordmark(size: 46).padding(.top, 18).offset(y: float ? -12 : 0)
            }
            .padding(.horizontal, 22).padding(.vertical, 34)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { glow = true }
            withAnimation(.easeInOut(duration: 1.3).repeatForever(autoreverses: true)) { float = true }
        }
    }
}

struct EntryList: View {
    let items: [Entry]
    let empty: String
    let onOpen: (Entry) -> Void

    var body: some View {
        if items.isEmpty {
            Text(empty).font(NF.text(15, .medium)).foregroundColor(NC.ink.opacity(0.5))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 10) {
                    ForEach(items) { e in EntryRow(entry: e, onOpen: onOpen) }
                }
            }
        }
    }
}

struct EntryRow: View {
    let entry: Entry
    let onOpen: (Entry) -> Void
    private static let df: DateFormatter = { let f = DateFormatter(); f.dateFormat = "d MMM"; return f }()

    var body: some View {
        BounceButton(action: { onOpen(entry) }) {
            HStack(spacing: 10) {
                if let first = entry.photos.first {
                    PhotoImageView(ref: first, fill: true, maxPixel: 200)
                        .frame(width: 52, height: 52).clipShape(RoundedRectangle(cornerRadius: 12)).clipped()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.title.isEmpty ? "Untitled" : entry.title)
                        .font(NF.text(16, .bold)).foregroundColor(NC.ink).lineLimit(1)
                    Text("\(Self.df.string(from: entry.createdAt)) · \(entry.body.replacingOccurrences(of: "\n", with: " "))")
                        .font(NF.text(13)).foregroundColor(NC.ink.opacity(0.7)).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 18).fill(NC.ink.opacity(0.07)))
        }
    }
}
