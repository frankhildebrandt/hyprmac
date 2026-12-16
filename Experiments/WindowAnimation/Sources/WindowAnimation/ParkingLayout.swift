import CoreGraphics

struct ParkingLayout {
  let displays: [CGRect]

  func overlaps(of frame: CGRect) -> [CGSize] {
    displays.map { display in
      let overlap = display.intersection(frame)
      return overlap.isEmpty ? .zero : overlap.size
    }
  }

  /// AppKit coordinates grow upwards from the primary display's bottom left.
  func targets(for size: CGSize, on index: Int, inset: CGFloat = 1) -> [CGRect] {
    let display = displays[index]
    let y = display.minY - size.height + inset
    return [display.minX - size.width + inset, display.maxX - inset].map { x in
      CGRect(origin: CGPoint(x: x, y: y), size: size)
    }.filter { target in
      displays.indices.allSatisfy { $0 == index || displays[$0].intersection(target).isEmpty }
    }
  }
}
