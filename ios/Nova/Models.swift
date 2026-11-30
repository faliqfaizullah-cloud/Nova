import SwiftUI
import UIKit
import CoreImage
import ImageIO

// MARK: - Notes / journal entries
enum EntryType: String, Codable { case note, journal, photo }

struct Entry: Identifiable, Codable, Equatable {
    var id: String = UUID().uuidString
    var type: EntryType
    var title: String = ""
    var body: String = ""
    var photos: [String] = []          // "filename#tint"
    var createdAt: Date = Date()
}

// MARK: - Journal book
enum ElType: String, Codable { case photo, sticker, text }

struct Element: Identifiable, Codable, Equatable {
    var id: String = UUID().uuidString
    var type: ElType
    var data: String                    // filename (photo/sticker) or text
    var x: Double = 0.5                 // centre, 0...1 of the spread
    var y: Double = 0.5
    var scale: Double = 1
    var rot: Double = 0                 // degrees
    var framed: Bool = true             // polaroid + tape
    var color: Int = 0
}

struct Spread: Identifiable, Codable, Equatable {
    var id: String = UUID().uuidString
    var paper: Int = 0
    var elements: [Element] = []
    var title: String = ""
}

enum BookLayout {
    static let aspect: CGFloat = 1.3
    static let papers: [UInt32] = [0xFBF7EF, 0xEBD9BC, 0xDCE9F5, 0xF8DDE3, 0x2B2F3A]
    static let inks: [UInt32] = [0x1A1A1A, 0xFFFFFF, 0xC4551B, 0x0D4A2F, 0x3B5BDB, 0xD6336C]
    static func isDark(_ paper: Int) -> Bool { paper % papers.count == 4 }
}

// MARK: - Photo references ("file#tint")
enum PhotoRef {
    static func file(_ ref: String) -> String { ref.components(separatedBy: "#").first ?? ref }
    static func tint(_ ref: String) -> Int { Int(ref.components(separatedBy: "#").dropFirst().first ?? "0") ?? 0 }
    static func with(_ file: String, tint: Int) -> String { "\(file)#\(tint)" }
    static func isCut(_ ref: String) -> Bool { file(ref).hasSuffix("_cut.png") }
    static func original(_ file: String) -> String { file.replacingOccurrences(of: "_cut.png", with: ".jpg") }
}

// MARK: - Store
final class Store: ObservableObject {
    @Published var entries: [Entry] = []
    @Published var spreads: [Spread] = []
    @Published var bookTitle = "Journal"
    private var saveWork: DispatchWorkItem?

    private struct Disk: Codable { var entries: [Entry]; var spreads: [Spread]; var bookTitle: String }
    private static var fileURL: URL { ImageStore.docs.appendingPathComponent("nova.json") }

    init() {
        if let d = try? Data(contentsOf: Self.fileURL),
           let disk = try? JSONDecoder().decode(Disk.self, from: d) {
            entries = disk.entries; spreads = disk.spreads; bookTitle = disk.bookTitle
        }
        if spreads.isEmpty { spreads = [Spread()]; save() }
    }

    func save() {
        let disk = Disk(entries: entries, spreads: spreads, bookTitle: bookTitle)
        if let d = try? JSONEncoder().encode(disk) { try? d.write(to: Self.fileURL, options: .atomic) }
    }
    func saveSoon() {
        saveWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.save() }
        saveWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: w)
    }

    // entries
    func upsert(_ e: Entry) {
        if let i = entries.firstIndex(where: { $0.id == e.id }) { entries[i] = e } else { entries.insert(e, at: 0) }
        save()
    }
    func delete(_ e: Entry) {
        entries.removeAll { $0.id == e.id }
        e.photos.forEach { ImageStore.deleteFiles($0) }
        save()
    }

    // book
    func rename(_ t: String) {
        let s = t.trimmingCharacters(in: .whitespacesAndNewlines)
        bookTitle = s.isEmpty ? "Journal" : s
        save()
    }
    @discardableResult
    func addSpread() -> Spread {
        let s = Spread(paper: spreads.count % BookLayout.papers.count)
        spreads.append(s); save(); return s
    }
    func removeSpread(_ id: String) {
        spreads.removeAll { $0.id == id }
        if spreads.isEmpty { spreads = [Spread()] }
        save()
    }
    func duplicate(_ id: String) {
        guard let i = spreads.firstIndex(where: { $0.id == id }) else { return }
        var c = spreads[i]
        c.id = UUID().uuidString
        c.elements = c.elements.map { var e = $0; e.id = UUID().uuidString; return e }
        spreads.insert(c, at: i + 1); save()
    }
    func mutateSpread(_ id: String, _ f: (inout Spread) -> Void) {
        guard let i = spreads.firstIndex(where: { $0.id == id }) else { return }
        f(&spreads[i]); saveSoon()
    }
    func mutateElement(_ sid: String, _ eid: String, _ f: (inout Element) -> Void) {
        guard let i = spreads.firstIndex(where: { $0.id == sid }),
              let j = spreads[i].elements.firstIndex(where: { $0.id == eid }) else { return }
        f(&spreads[i].elements[j]); saveSoon()
    }
}

// MARK: - Colorways (same tints as the Android app)
struct Colorway {
    let name: String
    let r: [CGFloat], g: [CGFloat], b: [CGFloat], bias: [CGFloat]
    static func lerp(_ a: Colorway, _ b: Colorway, _ t: CGFloat) -> Colorway {
        func l(_ x: [CGFloat], _ y: [CGFloat]) -> [CGFloat] { zip(x, y).map { $0 + ($1 - $0) * t } }
        return Colorway(name: a.name, r: l(a.r, b.r), g: l(a.g, b.g), b: l(a.b, b.b), bias: l(a.bias, b.bias))
    }
}
let colorways: [Colorway] = [
    Colorway(name: "Original", r: [1, 0, 0, 0], g: [0, 1, 0, 0], b: [0, 0, 1, 0], bias: [0, 0, 0, 0]),
    Colorway(name: "Sun", r: [1.25, 0, 0, 0], g: [0, 0.9, 0, 0], b: [0, 0, 0.4, 0], bias: [12 / 255, 0, 0, 0]),
    Colorway(name: "Forest", r: [0.5, 0, 0, 0], g: [0, 0.95, 0, 0], b: [0, 0, 0.55, 0], bias: [0, 6 / 255, 0, 0]),
    Colorway(name: "Berry", r: [1.05, 0, 0, 0], g: [0, 0.55, 0, 0], b: [0, 0, 0.85, 0], bias: [0, 0, 12 / 255, 0])
]

// MARK: - Image storage / loading
enum ImageStore {
    static let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    static let dir: URL = {
        let u = docs.appendingPathComponent("photos")
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }()
    static let ciContext = CIContext()
    private static let cache = NSCache<NSString, UIImage>()

    static func url(_ name: String) -> URL { dir.appendingPathComponent(name) }
    static func newName(_ ext: String) -> String {
        "nova_\(Int(Date().timeIntervalSince1970 * 1000))_\(Int.random(in: 0..<9999)).\(ext)"
    }

    /// Redraws upright (bakes EXIF rotation) and downsizes.
    static func normalized(_ img: UIImage, maxSide: CGFloat, opaque: Bool) -> UIImage {
        let s = img.size
        let k = min(1, maxSide / max(s.width, s.height))
        let target = CGSize(width: max(1, s.width * k), height: max(1, s.height * k))
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1; f.opaque = opaque
        return UIGraphicsImageRenderer(size: target, format: f).image { _ in
            img.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    static func saveJPEG(_ img: UIImage) -> String? {
        let n = normalized(img, maxSide: 2400, opaque: true)
        guard let d = n.jpegData(compressionQuality: 0.85) else { return nil }
        let name = newName("jpg")
        do { try d.write(to: url(name)); return name } catch { return nil }
    }
    static func savePNG(_ img: UIImage, name: String) -> String? {
        guard let d = img.pngData() else { return nil }
        do { try d.write(to: url(name)); cache.removeAllObjects(); return name } catch { return nil }
    }

    static func thumbnail(_ name: String, maxPixel: CGFloat) -> UIImage? {
        let key = "\(name)@\(Int(maxPixel))" as NSString
        if let c = cache.object(forKey: key) { return c }
        guard let src = CGImageSourceCreateWithURL(url(name) as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        let ui = UIImage(cgImage: cg)
        cache.setObject(ui, forKey: key)
        return ui
    }

    static func apply(_ cw: Colorway, to img: UIImage) -> UIImage {
        guard let ci = CIImage(image: img), let f = CIFilter(name: "CIColorMatrix") else { return img }
        f.setValue(ci, forKey: kCIInputImageKey)
        f.setValue(CIVector(values: cw.r, count: 4), forKey: "inputRVector")
        f.setValue(CIVector(values: cw.g, count: 4), forKey: "inputGVector")
        f.setValue(CIVector(values: cw.b, count: 4), forKey: "inputBVector")
        f.setValue(CIVector(x: 0, y: 0, z: 0, w: 1), forKey: "inputAVector")
        f.setValue(CIVector(values: cw.bias, count: 4), forKey: "inputBiasVector")
        guard let out = f.outputImage, let cg = ciContext.createCGImage(out, from: out.extent) else { return img }
        return UIImage(cgImage: cg)
    }

    /// Loads "file#tint" (tinted copy is cached).
    static func image(_ ref: String, maxPixel: CGFloat = 1200) -> UIImage? {
        let tint = PhotoRef.tint(ref) % colorways.count
        let name = PhotoRef.file(ref)
        if tint == 0 { return thumbnail(name, maxPixel: maxPixel) }
        let key = "\(name)@\(Int(maxPixel))#\(tint)" as NSString
        if let c = cache.object(forKey: key) { return c }
        guard let base = thumbnail(name, maxPixel: maxPixel) else { return nil }
        let t = apply(colorways[tint], to: base)
        cache.setObject(t, forKey: key)
        return t
    }

    static func deleteFiles(_ ref: String) {
        let f = PhotoRef.file(ref)
        try? FileManager.default.removeItem(at: url(f))
        if f.hasSuffix("_cut.png") { try? FileManager.default.removeItem(at: url(PhotoRef.original(f))) }
    }
}

struct PhotoImageView: View {
    let ref: String
    var fill = true
    var maxPixel: CGFloat = 1000
    var body: some View {
        if let ui = ImageStore.image(ref, maxPixel: maxPixel) {
            Image(uiImage: ui).resizable().aspectRatio(contentMode: fill ? .fill : .fit)
        } else {
            Color.gray.opacity(0.2)
        }
    }
}

/// Cut-out hero that smoothly cycles through the colorways forever.
struct Showcase: View {
    let ref: String
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0)) { tl in
            let n = Double(colorways.count)
            let t = (tl.date.timeIntervalSinceReferenceDate / 1.8).truncatingRemainder(dividingBy: n)
            let i = min(Int(t), colorways.count - 1)
            let raw = min(max((t - Double(i) - 0.55) / 0.45, 0), 1)
            let f = CGFloat(raw * raw * (3 - 2 * raw))
            let cw = Colorway.lerp(colorways[i], colorways[(i + 1) % colorways.count], f)
            if let base = ImageStore.thumbnail(PhotoRef.file(ref), maxPixel: 500) {
                Image(uiImage: ImageStore.apply(cw, to: base)).resizable().scaledToFit()
            }
        }
    }
}
