import AppKit
import CoreImage.CIFilterBuiltins

/// Draws a text as a QR code. One module has the size of several pixels, so that it stays sharp.
enum QRCode {
  private static let module = 16.0

  static func png(_ text: String) -> Data? {
    let filter = CIFilter.qrCodeGenerator()
    filter.message = Data(text.utf8)
    filter.correctionLevel = "M"
    let scale = CGAffineTransform(scaleX: module, y: module)
    guard let image = filter.outputImage?.samplingNearest().transformed(by: scale),
      let bitmap = CIContext().createCGImage(image, from: image.extent)
    else { return nil }
    return NSBitmapImageRep(cgImage: bitmap).representation(using: .png, properties: [:])
  }
}
