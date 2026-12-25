import CoreVideo
import Vision

/// Finds the people in a picture and answers with a mask of the same size, or nil if there is nobody.
typealias PersonMask = @Sendable (CVPixelBuffer) throws -> CVPixelBuffer?

enum ForegroundMask {
  /// Everything in the foreground, on this Mac. Masks for people alone have holes where a microphone hides the body.
  static let find: PersonMask = { picture in
    let handler = VNImageRequestHandler(cvPixelBuffer: picture)
    let request = VNGenerateForegroundInstanceMaskRequest()
    try handler.perform([request])
    guard let found = request.results?.first, !found.allInstances.isEmpty else { return nil }
    return try found.generateScaledMaskForImage(forInstances: found.allInstances, from: handler)
  }
}
