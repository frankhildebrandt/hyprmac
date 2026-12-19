extension WindowSettings.BackgroundShader {
  /// Display P3 colors for the shadow, horizon, cloud body and sunlit edge.
  var palette: SIMD4<UInt32> {
    switch self {
    case .rainbowClouds: SIMD4(0x160D38, 0x221D50, 0x0085BB, 0x62EDFF)
    case .sunsetClouds: SIMD4(0x21102F, 0x51213C, 0xBF3338, 0xFFCA72)
    case .hotPinkClouds: SIMD4(0x160830, 0x360C45, 0xA6096E, 0xF74796)
    case .turquoiseClouds: SIMD4(0x041C2B, 0x063D4B, 0x009E9D, 0x37EEE0)
    case .violetClouds: SIMD4(0x140A35, 0x270F52, 0x611CCC, 0xAE68FF)
    case .blueClouds: SIMD4(0x081333, 0x0C2652, 0x115FC9, 0x47ABFF)
    case .greenClouds: SIMD4(0x071F20, 0x103B2B, 0x0E9934, 0x67EC7F)
    case .amberClouds: SIMD4(0x270F11, 0x451D0B, 0xB34E06, 0xFFC638)
    case .redClouds: SIMD4(0x250A1A, 0x400E1B, 0xBB1229, 0xFF5146)
    default: .zero
    }
  }
}
