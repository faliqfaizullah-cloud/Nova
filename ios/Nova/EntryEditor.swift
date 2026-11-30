import SwiftUI

struct EntryEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let initial: Entry
    let isNew: Bool

    @State private var title: String
    @State private var bodyText: String
    @State private var photos: [String]
    @State private var sel: Int?
    @State private var busy = false
    @State private var showPicker = false
    @State private var showCamera = false
    @State private var message: String?

    init(entry: Entry, isNew: Bool) {
        initial = entry
        self.isNew = isNew
        _title = State(initialValue: entry.title)
        _bodyText = State(initialValue: entry.body)
        _photos = State(initialValue: entry.photos)
    }

    private var bg: Color {
        switch initial.type { case .note: return NC.paper; case .journal: return NC.yellow; case .photo: return NC.orange }
    }

    private func commit() {
        var e = initial
        e.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        e.body = bodyText.trimmingCharacters(in: .whitespacesAndNewlines)
        e.photos = photos
        if e.title.isEmpty && e.body.isEmpty && e.photos.isEmpty { dismiss(); return }
        Haptics.confirm()
        store.upsert(e)
        dismiss()
    }

    private func add(_ imgs: [UIImage]) {
        for i in imgs { if let n = ImageStore.saveJPEG(i) { photos.append(PhotoRef.with(n, tint: 0)) } }
    }

    private func cutOut() {
        guard let i = sel, photos.indices.contains(i), !busy else { return }
        let ref = photos[i]
        guard let src = ImageStore.thumbnail(PhotoRef.file(ref), maxPixel: 1536) else { return }
        busy = true
        CutOut.run(src, outline: false) { out in
            busy = false
            guard let out = out else {
                message = CutOut.supportsAnySubject
                    ? "Couldn't find a subject in this photo."
                    : "On iOS 15/16 cut-out works for photos of people. Update to iOS 17 to cut out any object."
                return
            }
            let name = PhotoRef.file(ref).replacingOccurrences(of: ".jpg", with: "") + "_cut.png"
            if ImageStore.savePNG(out, name: name) != nil {
                Haptics.confirm()
                if photos.indices.contains(i) { photos[i] = PhotoRef.with(name, tint: PhotoRef.tint(ref)) }
            }
        }
    }

    private func restore() {
        guard let i = sel, photos.indices.contains(i) else { return }
        let orig = PhotoRef.original(PhotoRef.file(photos[i]))
        if FileManager.default.fileExists(atPath: ImageStore.url(orig).path) {
            photos[i] = PhotoRef.with(orig, tint: PhotoRef.tint(photos[i]))
        }
    }

    private func nextColor() {
        guard let i = sel, photos.indices.contains(i) else { return }
        photos[i] = PhotoRef.with(PhotoRef.file(photos[i]), tint: (PhotoRef.tint(photos[i]) + 1) % colorways.count)
    }

    var body: some View {
        ZStack {
            FloralBackdrop().ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Wordmark(size: 34)
                    Spacer()
                    if !isNew {
                        Button { Haptics.confirm(); store.delete(initial); dismiss() } label: {
                            Text("DELETE").font(NF.text(13, .bold)).foregroundColor(NC.ink.opacity(0.6)).padding(8)
                        }.buttonStyle(BounceStyle())
                    }
                    Text(initial.type.rawValue.uppercased()).font(NF.text(13, .bold)).foregroundColor(NC.ink)
                }
                TextField("Title", text: $title)
                    .font(NF.display(30)).foregroundColor(NC.ink).padding(.top, 14)
                ZStack(alignment: .topLeading) {
                    if bodyText.isEmpty {
                        Text("Start writing…").font(NF.text(18)).foregroundColor(NC.ink.opacity(0.35))
                            .padding(.top, 8).padding(.leading, 5)
                    }
                    TextEditor(text: $bodyText).font(NF.text(18)).foregroundColor(NC.ink)
                }
                .frame(maxHeight: .infinity)

                if !photos.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(photos.enumerated()), id: \.offset) { i, ref in
                                ZStack(alignment: .topTrailing) {
                                    BounceButton(action: { sel = (sel == i) ? nil : i }) {
                                        PhotoImageView(ref: ref, fill: true, maxPixel: 300)
                                            .frame(width: 92, height: 92)
                                            .background(NC.ink.opacity(0.08))
                                            .clipShape(RoundedRectangle(cornerRadius: 16)).clipped()
                                            .overlay(RoundedRectangle(cornerRadius: 16)
                                                .stroke(NC.ink, lineWidth: sel == i ? 3 : 0))
                                    }
                                    BounceButton(action: { photos.remove(at: i); sel = nil }) {
                                        Text("×").font(NF.text(16, .bold)).foregroundColor(NC.paper)
                                            .frame(width: 24, height: 24).background(Circle().fill(NC.ink))
                                    }.padding(4)
                                }
                            }
                        }.padding(.vertical, 4)
                    }
                    if let s = sel, photos.indices.contains(s) {
                        HStack(spacing: 8) {
                            if PhotoRef.isCut(photos[s]) { tool("Restore") { restore() } }
                            else { tool(busy ? "Cutting out…" : "Cut out") { cutOut() } }
                            tool("Color: \(colorways[PhotoRef.tint(photos[s]) % colorways.count].name)") { nextColor() }
                        }.padding(.top, 4)
                    } else {
                        Text("Tap a photo to cut out or recolor it").font(NF.text(12)).foregroundColor(NC.ink.opacity(0.55)).padding(.top, 4)
                    }
                }

                HStack(spacing: 8) {
                    Spacer()
                    PillButton(title: "Camera") { showCamera = true }
                    PillButton(title: "Gallery") { showPicker = true }
                    PillButton(title: "Save") { commit() }
                    Spacer()
                }.padding(.top, 14)
            }
            .padding(24)
            .background(RoundedRectangle(cornerRadius: 44, style: .continuous).fill(bg))
            .padding(16)
        }
        .tint(NC.ink)
        .sheet(isPresented: $showPicker) { PhotoPicker(limit: 10) { add($0) } }
        .fullScreenCover(isPresented: $showCamera) { CameraPicker(isPresented: $showCamera) { if let i = $0 { add([i]) } }.ignoresSafeArea() }
        .alert("Nova", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(message ?? "") }
    }

    private func tool(_ t: String, _ a: @escaping () -> Void) -> some View {
        BounceButton(action: a) {
            Text(t).font(NF.text(14, .semibold)).foregroundColor(NC.ink)
                .padding(.horizontal, 16).padding(.vertical, 9)
                .background(Capsule().fill(NC.ink.opacity(0.1)))
                .overlay(Capsule().stroke(NC.ink, lineWidth: 1.5))
        }
    }
}
