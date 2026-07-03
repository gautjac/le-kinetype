import Foundation
import AVFoundation
import CoreGraphics
import CoreVideo

/// Renders a `KinetypeDocument` to a ProRes 4444 `.mov` **with alpha**, so the
/// title can be dropped straight over footage in Final Cut Pro. This is the
/// guaranteed-to-work export path — every frame is baked from `FrameRenderer`,
/// so per-character kinetic motion is fully preserved.
public struct MovieExporter {

    public enum ExportError: Error, LocalizedError {
        case cannotCreateWriter
        case cannotStart
        case pixelBufferPoolUnavailable
        case cannotCreatePixelBuffer
        case renderFailed
        case writerFailed(String)

        public var errorDescription: String? {
            switch self {
            case .cannotCreateWriter:        return "Impossible de créer l'encodeur ProRes."
            case .cannotStart:               return "Impossible de démarrer l'export."
            case .pixelBufferPoolUnavailable:return "Tampon de pixels indisponible."
            case .cannotCreatePixelBuffer:   return "Impossible d'allouer une image."
            case .renderFailed:              return "Le rendu d'une image a échoué."
            case .writerFailed(let m):       return "Échec de l'encodeur : \(m)"
            }
        }
    }

    /// Reference box for state shared across the serial media-data callback.
    /// All access happens on one serial queue, so this is safe.
    private final class ExportState: @unchecked Sendable {
        var frame = 0
        var thrown: Error?
    }

    public let document: KinetypeDocument
    /// Pixel scale (1 = canvas size, 2 = retina/oversampled). Export honors it.
    public let pixelScale: CGFloat

    public init(document: KinetypeDocument, pixelScale: CGFloat = 1) {
        self.document = document
        self.pixelScale = pixelScale
    }

    /// Export to `url`. `progress` is called on an arbitrary queue with a value
    /// in `[0, 1]`. Blocks until finished.
    public func export(to url: URL,
                       progress: (@Sendable (Double) -> Void)? = nil) throws {
        try? FileManager.default.removeItem(at: url)

        let width = Int((document.canvasWidth * Double(pixelScale)).rounded())
        let height = Int((document.canvasHeight * Double(pixelScale)).rounded())

        guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mov) else {
            throw ExportError.cannotCreateWriter
        }

        let settings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.proRes4444,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
        ]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        input.expectsMediaDataInRealTime = false

        // 32ARGB carries a real alpha channel that ProRes 4444 preserves.
        let attrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
        ]
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input, sourcePixelBufferAttributes: attrs)

        guard writer.canAdd(input) else { throw ExportError.cannotCreateWriter }
        writer.add(input)

        guard writer.startWriting() else {
            throw ExportError.writerFailed(writer.error?.localizedDescription ?? "startWriting")
        }
        writer.startSession(atSourceTime: .zero)

        let renderer = FrameRenderer(document: document)
        let fps = document.fps
        let total = document.frameCount
        let timescale = CMTimeScale(fps)

        let semaphore = DispatchSemaphore(value: 0)
        let queue = DispatchQueue(label: "app.atelier.lekinetype.export")
        // `frame` and `thrown` must survive across the many invocations of the
        // media-data callback (it is called repeatedly as the writer drains), so
        // they live in a reference box rather than as closure-local vars.
        let state = ExportState()

        input.requestMediaDataWhenReady(on: queue) {
            while input.isReadyForMoreMediaData {
                if state.frame >= total {
                    input.markAsFinished()
                    semaphore.signal()
                    return
                }
                let frame = state.frame
                let time = Double(frame) / Double(fps)
                do {
                    let buffer = try self.makePixelBuffer(adaptor: adaptor,
                                                          renderer: renderer,
                                                          time: time,
                                                          width: width, height: height)
                    let pts = CMTime(value: CMTimeValue(frame), timescale: timescale)
                    if !adaptor.append(buffer, withPresentationTime: pts) {
                        state.thrown = ExportError.writerFailed(
                            writer.error?.localizedDescription ?? "append")
                        input.markAsFinished()
                        semaphore.signal()
                        return
                    }
                    progress?(Double(frame + 1) / Double(total))
                } catch {
                    state.thrown = error
                    input.markAsFinished()
                    semaphore.signal()
                    return
                }
                state.frame += 1
            }
        }

        semaphore.wait()
        if let thrown = state.thrown { throw thrown }

        let finishSem = DispatchSemaphore(value: 0)
        writer.finishWriting { finishSem.signal() }
        finishSem.wait()

        if writer.status != .completed {
            throw ExportError.writerFailed(writer.error?.localizedDescription
                                           ?? "status \(writer.status.rawValue)")
        }
    }

    private func makePixelBuffer(adaptor: AVAssetWriterInputPixelBufferAdaptor,
                                 renderer: FrameRenderer, time: Double,
                                 width: Int, height: Int) throws -> CVPixelBuffer {
        guard let pool = adaptor.pixelBufferPool else {
            throw ExportError.pixelBufferPoolUnavailable
        }
        var pb: CVPixelBuffer?
        let status = CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pb)
        guard status == kCVReturnSuccess, let buffer = pb else {
            throw ExportError.cannotCreatePixelBuffer
        }

        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }

        let cs = CGColorSpaceCreateDeviceRGB()
        // 32ARGB → premultipliedFirst, big-endian ordering.
        let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue
                       | CGBitmapInfo.byteOrder32Big.rawValue
        guard let ctx = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: width, height: height,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: cs, bitmapInfo: bitmapInfo) else {
            throw ExportError.renderFailed
        }
        ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))
        renderer.draw(in: ctx, time: time, pixelScale: pixelScale, transparent: true)
        return buffer
    }
}
