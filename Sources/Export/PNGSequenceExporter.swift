import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Renders a `KinetypeDocument` to a numbered PNG sequence **with alpha**, in a
/// directory. A secondary export path for pipelines that prefer image sequences.
public struct PNGSequenceExporter {

    public enum ExportError: Error, LocalizedError {
        case cannotCreateDirectory
        case renderFailed(Int)
        case writeFailed(Int)

        public var errorDescription: String? {
            switch self {
            case .cannotCreateDirectory: return "Impossible de créer le dossier de sortie."
            case .renderFailed(let f):   return "Rendu de l'image \(f) impossible."
            case .writeFailed(let f):    return "Écriture de l'image \(f) impossible."
            }
        }
    }

    public let document: KinetypeDocument
    public let pixelScale: CGFloat

    public init(document: KinetypeDocument, pixelScale: CGFloat = 1) {
        self.document = document
        self.pixelScale = pixelScale
    }

    /// Export into `directory` (created if needed). Files are named
    /// `frame_0000.png`, `frame_0001.png`, … Returns the number written.
    @discardableResult
    public func export(to directory: URL,
                       progress: (@Sendable (Double) -> Void)? = nil) throws -> Int {
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            throw ExportError.cannotCreateDirectory
        }

        let renderer = FrameRenderer(document: document)
        let total = document.frameCount
        let fps = document.fps

        for frame in 0..<total {
            let time = Double(frame) / Double(fps)
            guard let ctx = renderer.makeBitmap(time: time, pixelScale: pixelScale,
                                                transparent: true),
                  let image = ctx.makeImage() else {
                throw ExportError.renderFailed(frame)
            }
            let name = String(format: "frame_%04d.png", frame)
            let url = directory.appendingPathComponent(name)
            guard let dest = CGImageDestinationCreateWithURL(
                url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
                throw ExportError.writeFailed(frame)
            }
            CGImageDestinationAddImage(dest, image, nil)
            if !CGImageDestinationFinalize(dest) {
                throw ExportError.writeFailed(frame)
            }
            progress?(Double(frame + 1) / Double(total))
        }
        return total
    }
}
