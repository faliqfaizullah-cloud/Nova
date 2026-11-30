import SwiftUI

struct IDBox: Identifiable { let id: String }
struct ShareItem: Identifiable { let id = UUID(); let image: UIImage }

struct RoundIcon: View {
    let symbol: String
    var filled = false
    var selected = false
    var size: CGFloat = 48
    let action: () -> Void
    var body: some View {
        BounceButton(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.38, weight: .semibold))
                .foregroundColor(filled ? NC.ink : .white)
                .frame(width: size, height: size)
                .background(Circle().fill(filled ? Color.white : Color.clear))
                .overlay(Circle().stroke(Color.white.opacity(selected ? 1 : 0.35), lineWidth: filled ? 0 : (selected ? 2 : 1)))
                .shadow(color: .black.opacity(filled ? 0.25 : 0), radius: 6, y: 3)
        }
    }
}

struct BookView: View {
    @EnvironmentObject var store: Store
    let onClose: () -> Void

    @State private var index = 0
    @State private var grid = false
    @State private var query: String?
    @State private var showMore = false
    @State private var renaming = false
    @State private var titleFor: String?
    @State private var editing: IDBox?
    @State private var share: ShareItem?

    private var visible: [Spread] {
        guard let q = query, !q.isEmpty else { return store.spreads }
        return store.spreads.filter { s in
            s.title.localizedCaseInsensitiveContains(q) ||
            s.elements.contains { $0.type == .text && $0.data.localizedCaseInsensitiveContains(q) }
        }
    }
    private var idx: Int { min(max(index, 0), max(0, visible.count - 1)) }
    private var cur: Spread? { visible.indices.contains(idx) ? visible[idx] : nil }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x4A5680), Color(hex: 0x3C4770), Color(hex: 0x2C3556)],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: 0) {
                BounceButton(action: onClose) {
                    Image(systemName: "ellipsis").foregroundColor(.white.opacity(0.7)).padding(12)
                }
                HStack {
                    HStack(spacing: 10) {
                        RoundIcon(symbol: "book", selected: !grid) { grid = false }
                        RoundIcon(symbol: "square.grid.2x2", selected: grid) { grid = true }
                    }
                    Spacer()
                    HStack(spacing: 10) {
                        RoundIcon(symbol: "magnifyingglass", selected: query != nil) { query = (query == nil) ? "" : nil }
                        RoundIcon(symbol: "line.3.horizontal") { renaming = true }
                    }
                }.padding(.horizontal, 16)

                if query != nil {
                    TextField("Search titles and text", text: Binding(get: { query ?? "" }, set: { query = $0 }))
                        .foregroundColor(.white).padding(.horizontal, 18).padding(.vertical, 12)
                        .background(Capsule().fill(Color.white.opacity(0.14)))
                        .padding(.horizontal, 24).padding(.top, 10)
                }

                BounceButton(action: { renaming = true }) {
                    Text(store.bookTitle).font(NF.text(34, .bold)).foregroundColor(.white).lineLimit(1)
                }.padding(.top, 8)
                Text(visible.isEmpty ? "0 Pages" : "Page \(idx + 1) of \(visible.count)")
                    .font(NF.text(15, .semibold)).foregroundColor(.white.opacity(0.7)).padding(.top, 2)

                Group {
                    if visible.isEmpty {
                        Text("No pages match").font(NF.text(16)).foregroundColor(.white.opacity(0.6))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if grid {
                        ScrollView(showsIndicators: false) {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                                ForEach(Array(visible.enumerated()), id: \.element.id) { i, s in
                                    BounceButton(action: { index = i; grid = false }) { SpreadCanvas(spread: s) }
                                }
                            }.padding(16)
                        }
                    } else {
                        BookFlipView(spreads: visible, index: $index, onOpen: { editing = IDBox(id: $0.id) })
                    }
                }
                .frame(maxHeight: .infinity)

                if let c = cur, !grid {
                    BounceButton(action: { titleFor = c.id }) {
                        Text(c.title.isEmpty ? "＋ Add a title to this page" : c.title)
                            .font(NF.text(16, .semibold)).foregroundColor(.white.opacity(c.title.isEmpty ? 0.6 : 1))
                            .lineLimit(1).padding(.horizontal, 24).padding(.vertical, 10)
                    }
                }

                if showMore, let c = cur {
                    VStack(spacing: 8) {
                        ChipPill(title: "Duplicate page") { store.duplicate(c.id); index = idx + 1; showMore = false; Haptics.confirm() }
                        ChipPill(title: "Change paper") {
                            store.mutateSpread(c.id) { $0.paper = ($0.paper + 1) % BookLayout.papers.count }; showMore = false
                        }
                        ChipPill(title: "Clear page") { store.mutateSpread(c.id) { $0.elements = [] }; showMore = false; Haptics.confirm() }
                    }.padding(.bottom, 10)
                }

                HStack(spacing: 16) {
                    RoundIcon(symbol: "ellipsis", filled: true, size: 56) { showMore.toggle() }
                    RoundIcon(symbol: "square.and.arrow.up", filled: true, size: 56) {
                        if let c = cur, let img = Snapshot.render(c) { share = ShareItem(image: img) }
                    }
                    RoundIcon(symbol: "trash", filled: true, size: 56) {
                        if let c = cur { store.removeSpread(c.id); Haptics.confirm() }
                    }
                    RoundIcon(symbol: "plus", filled: true, size: 56) {
                        let s = store.addSpread()
                        Haptics.confirm(); query = nil; grid = false
                        index = store.spreads.count - 1
                        editing = IDBox(id: s.id)
                    }
                }.padding(.top, 2).padding(.bottom, 22)
            }

            if renaming {
                TextPrompt(title: "Name your journal", initial: store.bookTitle) { t in
                    renaming = false
                    if let t = t { store.rename(t) }
                }
            }
            if let id = titleFor, let s = store.spreads.first(where: { $0.id == id }) {
                TextPrompt(title: "Page title", initial: s.title) { t in
                    titleFor = nil
                    if let t = t { store.mutateSpread(id) { $0.title = t.trimmingCharacters(in: .whitespacesAndNewlines) } }
                }
            }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 40).onEnded { v in
                if v.startLocation.y < 140 && v.translation.height > 90 && abs(v.translation.height) > abs(v.translation.width) * 1.5 {
                    onClose()
                }
            }
        )
        .fullScreenCover(item: $editing) { box in BookEditor(spreadId: box.id) }
        .sheet(item: $share) { item in ShareSheet(items: [item.image]) }
    }
}

enum PickMode: String, Identifiable { case photo, sticker; var id: String { rawValue } }

struct BookEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let spreadId: String

    @State private var selId: String?
    @State private var busy = false
    @State private var pick: PickMode?
    @State private var showCamera = false
    @State private var prompt: String?        // "new" | "title" | element id
    @State private var message: String?

    private var spread: Spread? { store.spreads.first { $0.id == spreadId } }
    private var sel: Element? { spread?.elements.first { $0.id == selId } }

    private func add(_ type: ElType, _ data: String) {
        let e = Element(type: type, data: data,
                        x: 0.5 + Double.random(in: -0.15...0.15), y: 0.5 + Double.random(in: -0.15...0.15),
                        rot: Double.random(in: -5...5), framed: type == .photo)
        store.mutateSpread(spreadId) { $0.elements.append(e) }
        selId = e.id
    }
    private func update(_ id: String, _ f: (inout Element) -> Void) { store.mutateElement(spreadId, id, f) }

    private func addPhotos(_ imgs: [UIImage]) {
        for i in imgs { if let n = ImageStore.saveJPEG(i) { add(.photo, n) } }
    }
    private func addStickers(_ imgs: [UIImage]) {
        for img in imgs {
            busy = true
            CutOut.run(img, outline: true) { out in
                busy = false
                if let out = out, let name = ImageStore.savePNG(out, name: ImageStore.newName("png").replacingOccurrences(of: ".png", with: "_sticker.png")) {
                    Haptics.confirm(); add(.sticker, name)
                } else {
                    message = CutOut.supportsAnySubject
                        ? "Couldn't find a subject. Added as a photo instead."
                        : "On iOS 15/16 stickers work for photos of people. Added as a photo instead."
                    if let n = ImageStore.saveJPEG(img) { add(.photo, n) }
                }
            }
        }
    }
    private func cutSelected() {
        guard let e = sel, e.type == .photo, !busy,
              let src = ImageStore.thumbnail(PhotoRef.file(e.data), maxPixel: 1536) else { return }
        busy = true
        CutOut.run(src, outline: true) { out in
            busy = false
            if let out = out, let name = ImageStore.savePNG(out, name: PhotoRef.file(e.data).replacingOccurrences(of: ".jpg", with: "") + "_sticker.png") {
                Haptics.confirm()
                update(e.id) { $0.type = .sticker; $0.data = name; $0.framed = false }
            } else {
                message = CutOut.supportsAnySubject ? "Couldn't find a subject in this photo."
                    : "On iOS 15/16 cut-out works for photos of people."
            }
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x4A5680), Color(hex: 0x3C4770), Color(hex: 0x2C3556)],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            if let sp = spread {
                VStack(spacing: 0) {
                    HStack(spacing: 8) {
                        PillButton(title: "Done") { Haptics.confirm(); store.save(); dismiss() }
                        Spacer()
                        ChipPill(title: sp.title.isEmpty ? "Title" : "Title ✎") { prompt = "title" }
                        ChipPill(title: "Paper") { store.mutateSpread(spreadId) { $0.paper = ($0.paper + 1) % BookLayout.papers.count } }
                    }.padding(16)

                    SpreadCanvas(spread: sp, selectedId: selId, interactive: true,
                                 onSelect: { id in if selId != id { selId = id; Haptics.tick() } },
                                 onMutate: { id, f in update(id, f) },
                                 onBackgroundTap: { selId = nil })
                        .padding(.horizontal, 16)
                        .frame(maxHeight: .infinity)

                    Text(busy ? "Cutting out…" : "Drag to move · pinch to resize · twist to rotate")
                        .font(NF.text(12)).foregroundColor(.white.opacity(0.7)).padding(.vertical, 8)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            if let s = sel {
                                if s.type == .photo {
                                    ChipPill(title: s.framed ? "Frame: on" : "Frame: off") { update(s.id) { $0.framed.toggle() } }
                                    ChipPill(title: busy ? "Cutting out…" : "Cut out") { cutSelected() }
                                }
                                if s.type == .text {
                                    ChipPill(title: "Edit") { prompt = s.id }
                                    ChipPill(title: "Color") { update(s.id) { $0.color = ($0.color + 1) % BookLayout.inks.count } }
                                }
                                ChipPill(title: "Front") {
                                    store.mutateSpread(spreadId) { sp in
                                        if let i = sp.elements.firstIndex(where: { $0.id == s.id }) {
                                            let el = sp.elements.remove(at: i); sp.elements.append(el)
                                        }
                                    }
                                }
                                ChipPill(title: "Delete") {
                                    store.mutateSpread(spreadId) { $0.elements.removeAll { $0.id == s.id } }
                                    selId = nil; Haptics.confirm()
                                }
                            } else {
                                Text("Tap an item to edit it").font(NF.text(13)).foregroundColor(.white.opacity(0.6)).padding(.vertical, 9)
                            }
                        }.padding(.horizontal, 16)
                    }

                    HStack(spacing: 8) {
                        PillButton(title: "Photo") { pick = .photo }
                        PillButton(title: "Camera") { showCamera = true }
                        PillButton(title: "Sticker") { pick = .sticker }
                        PillButton(title: "Text") { prompt = "new" }
                    }.padding(.top, 12).padding(.bottom, 20)
                }
            }

            if let pr = prompt {
                let existing = spread?.elements.first { $0.id == pr }
                TextPrompt(title: pr == "title" ? "Page title" : (existing == nil ? "Add text" : "Edit text"),
                           initial: pr == "title" ? (spread?.title ?? "") : (existing?.data ?? "")) { t in
                    prompt = nil
                    guard let t = t?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty || pr == "title" else { return }
                    if pr == "title" { store.mutateSpread(spreadId) { $0.title = t } }
                    else if existing != nil { update(pr) { $0.data = t } }
                    else { add(.text, t) }
                }
            }
        }
        .tint(.white)
        .sheet(item: $pick) { mode in
            PhotoPicker(limit: 10) { imgs in
                if mode == .sticker { addStickers(imgs) } else { addPhotos(imgs) }
            }
        }
        .fullScreenCover(isPresented: $showCamera) { CameraPicker(isPresented: $showCamera) { if let i = $0 { addPhotos([i]) } }.ignoresSafeArea() }
        .alert("Nova", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(message ?? "") }
        .onDisappear { store.save() }
    }
}
