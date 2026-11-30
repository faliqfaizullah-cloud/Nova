import UIKit
import Vision
import CoreImage

/// On-device background removal.
/// iOS 17+: any subject (Vision foreground mask). iOS 15/16: people only (Vision person segmentation).
enum CutOut {
    static var supportsAnySubject: Bool { if #available(iOS 17.0, *) { return true } else { return false } }

    static func run(_ image: UIImage, outline: Bool, completion: @escaping (UIImage?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let src = ImageStore.normalized(image, maxSide: 1536, opaque: false)
            var result = cut(src)
            if outline, let r = result { result = addOutline(r) }
            DispatchQueue.main.async { completion(result) }
        }
    }

    private static func cut(_ image: UIImage) -> UIImage? {
        guard let cg = image.cgImage else { return nil }
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])
        if #available(iOS 17.0, *), let out = subjectCut(handler) { return out }
        return personCut(handler, cg)
    }

    @available(iOS 17.0, *)
    private static func subjectCut(_ handler: VNImageRequestHandler) -> UIImage? {
        let req = VNGenerateForegroundInstanceMaskRequest()
        do { try handler.perform([req]) } catch { return nil }
        guard let obs = req.results?.first, !obs.allInstances.isEmpty,
              let buf = try? obs.generateMaskedImage(ofInstances: obs.allInstances, from: handler, croppedToInstancesExtent: false)
        else { return nil }
        let ci = CIImage(cvPixelBuffer: buf)
        guard let cg = ImageStore.ciContext.createCGImage(ci, from: ci.extent) else { return nil }
        return UIImage(cgImage: cg)
    }

    private static func personCut(_ handler: VNImageRequestHandler, _ cg: CGImage) -> UIImage? {
        let req = VNGeneratePersonSegmentationRequest()
        req.qualityLevel = .accurate
        req.outputPixelFormat = kCVPixelFormatType_OneComponent8
        do { try handler.perform([req]) } catch { return nil }
        guard let mask = req.results?.first?.pixelBuffer, maskHasContent(mask) else { return nil }
        let img = CIImage(cgImage: cg)
        var m = CIImage(cvPixelBuffer: mask)
        m = m.transformed(by: CGAffineTransform(scaleX: img.extent.width / m.extent.width,
                                                y: img.extent.height / m.extent.height))
        guard let f = CIFilter(name: "CIBlendWithMask") else { return nil }
        f.setValue(img, forKey: kCIInputImageKey)
        f.setValue(CIImage(color: .clear).cropped(to: img.extent), forKey: kCIInputBackgroundImageKey)
        f.setValue(m, forKey: kCIInputMaskImageKey)
        guard let out = f.outputImage,
              let res = ImageStore.ciContext.createCGImage(out, from: img.extent) else { return nil }
        return UIImage(cgImage: res)
    }

    private static func maskHasContent(_ buf: CVPixelBuffer) -> Bool {
        CVPixelBufferLockBaseAddress(buf, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buf, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buf) else { return false }
        let w = CVPixelBufferGetWidth(buf), h = CVPixelBufferGetHeight(buf)
        let stride = CVPixelBufferGetBytesPerRow(buf)
        let p = base.assumingMemoryBound(to: UInt8.self)
        var hits = 0
        for y in Swift.stride(from: 0, to: h, by: 4) {
            for x in Swift.stride(from: 0, to: w, by: 4) where p[y * stride + x] > 128 { hits += 1 }
        }
        return hits > 20
    }

    /// White "sticker" border: white silhouette at many offsets, subject on top.
    static func addOutline(_ img: UIImage) -> UIImage {
        let r = max(img.size.width, img.size.height) * 0.012
        let pad = r + 3
        let size = CGSize(width: img.size.width + pad * 2, height: img.size.height + pad * 2)
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1; f.opaque = false
        return UIGraphicsImageRenderer(size: size, format: f).image { _ in
            let white = img.withTintColor(.white, renderingMode: .alwaysOriginal)
            for ring in [r, r * 0.5] {
                for k in 0..<24 {
                    let a = Double(k) * 2 * Double.pi / 24
                    white.draw(at: CGPoint(x: pad + CGFloat(cos(a)) * ring, y: pad + CGFloat(sin(a)) * ring))
                }
            }
            img.draw(at: CGPoint(x: pad, y: pad))
        }
    }
}
