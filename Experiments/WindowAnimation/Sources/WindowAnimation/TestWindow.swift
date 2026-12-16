import AppKit

@MainActor
func makeWindow(number: Int, title: String, frame: CGRect) -> NSWindow {
  let window = NSWindow(
    contentRect: .zero, styleMask: [.titled, .resizable], backing: .buffered, defer: false)
  window.title = "HyprMac  ·  \(title)"
  window.isReleasedWhenClosed = false
  window.ignoresMouseEvents = true
  window.animationBehavior = .none
  window.appearance = NSAppearance(named: .darkAqua)
  window.setFrame(frame, display: false)
  window.contentView = CalibrationView(number: number)
  window.orderFrontRegardless()
  return window
}

/// The fixed grid makes content scaling and redraw lag visible during resizing.
private final class CalibrationView: NSView {
  private let number: Int

  init(number: Int) {
    self.number = number
    super.init(frame: .zero)
  }

  required init?(coder: NSCoder) { nil }

  override func draw(_ dirtyRect: NSRect) {
    let accent = [NSColor.systemMint, .systemOrange, .systemIndigo, .systemPink][number]
    NSColor(white: 0.09, alpha: 1).setFill()
    bounds.fill()
    accent.withAlphaComponent(0.28).setFill()
    for x in stride(from: 12.0, to: bounds.width, by: 24) {
      for y in stride(from: 12.0, to: bounds.height, by: 24) {
        CGRect(x: x, y: y, width: 2, height: 2).fill()
      }
    }
    let label = "0\(number + 1)" as NSString
    let font = NSFont.monospacedDigitSystemFont(ofSize: 64, weight: .bold)
    let style: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: accent]
    let size = label.size(withAttributes: style)
    label.draw(
      at: CGPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2),
      withAttributes: style)
    let caption = "\(Int(bounds.width)) × \(Int(bounds.height)) pt" as NSString
    caption.draw(
      at: CGPoint(x: 18, y: 14),
      withAttributes: [
        .font: NSFont.monospacedSystemFont(ofSize: 13, weight: .medium),
        .foregroundColor: NSColor.white,
      ])
  }
}
