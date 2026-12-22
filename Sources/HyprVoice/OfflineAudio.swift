/// The helper receives mono, 16 kHz samples. Keep each window below Whisper's
/// limit and choose a low-energy cut rather than truncating a long dictation.
package enum OfflineAudio {
  package static func sections(_ audio: UnsafeBufferPointer<Float>) -> [Range<Int>] {
    let second = 16_000
    let block = second / 10
    var result = [Range<Int>]()
    var start = 0
    while audio.count - start > 28 * second {
      let end = start + 26 * second
      var cut = end
      var quietest = Float.infinity
      for index in stride(from: end, through: start + 20 * second, by: -block) {
        let energy = audio[index..<(index + block)].reduce(Float.zero) { $0 + $1 * $1 }
        if energy < quietest {
          cut = index + block / 2
          quietest = energy
        }
      }
      result.append(start..<cut)
      start = cut
    }
    if start < audio.count { result.append(start..<audio.count) }
    return result
  }
}
