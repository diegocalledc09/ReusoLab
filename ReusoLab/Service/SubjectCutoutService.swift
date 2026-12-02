import CoreImage
import ImageIO
import UIKit
import Vision

enum SubjectCutoutService {
  private static let context = CIContext()

  static func cutout(from data: Data) async -> UIImage? {
    let request = VNGenerateForegroundInstanceMaskRequest()
    let worker = Task.detached(priority: .userInitiated) { () -> UIImage? in
      let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: 1200
      ]
      guard !Task.isCancelled,
        let source = CGImageSourceCreateWithData(data as CFData, nil),
        let photo = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
      else { return nil }

      // ImageIO ya aplicó la orientación EXIF al lienzo de entrada.
      let handler = VNImageRequestHandler(cgImage: photo)
      do {
        try Task.checkCancellation()
        try handler.perform([request])
        guard !Task.isCancelled, let observation = request.results?.first,
          !observation.allInstances.isEmpty else { return nil }
        let mask = try observation.generateMask(forInstances: observation.allInstances)
        guard hasUsableCoverage(mask), !Task.isCancelled else { return nil }
        let buffer = try observation.generateMaskedImage(
          ofInstances: observation.allInstances, from: handler, croppedToInstancesExtent: false)
        let image = CIImage(cvPixelBuffer: buffer)
        guard !Task.isCancelled, let result = context.createCGImage(image, from: image.extent)
        else { return nil }
        return UIImage(cgImage: result)
      } catch { return nil }
    }
    return await withTaskCancellationHandler {
      await worker.value
    } onCancel: {
      worker.cancel()
      request.cancel()
    }
  }

  private static func hasUsableCoverage(_ mask: CVPixelBuffer) -> Bool {
    guard CVPixelBufferGetPixelFormatType(mask) == kCVPixelFormatType_OneComponent32Float,
      CVPixelBufferLockBaseAddress(mask, .readOnly) == kCVReturnSuccess else { return false }
    defer { CVPixelBufferUnlockBaseAddress(mask, .readOnly) }
    guard let base = CVPixelBufferGetBaseAddress(mask) else { return false }
    let width = CVPixelBufferGetWidth(mask)
    let height = CVPixelBufferGetHeight(mask)
    let stride = CVPixelBufferGetBytesPerRow(mask)
    var covered = 0
    for y in 0..<height {
      let row = base.advanced(by: y * stride).assumingMemoryBound(to: Float.self)
      for x in 0..<width where row[x] >= 0.5 { covered += 1 }
    }
    let fraction = Double(covered) / Double(width * height)
    return (0.02...0.95).contains(fraction)
  }
}
