/** Small movements that go with the words. One hand explains a phrase, the other one the next. */
const wave = (t, period, shift = 0) => Math.sin(2 * Math.PI * (t / period + shift))

/** An offset for the pose. A gesture keeps the arms, the talk then only moves the head. */
export function talk({ index, seconds, strength, mouth }, busy) {
  const beat = .5 + .5 * wave(seconds, 1.15, -.25), hand = strength * (1 - busy)
  const arm = [15 * hand, 5 * hand, -10 * hand, (30 + 13 * beat) * hand], palm = [-12 * hand, 6 * hand, (8 - 14 * beat) * hand, -46 * hand]
  const [armSide, handSide] = index % 2 ? ['armL', 'handL'] : ['armR', 'handR']
  return {
    head: [(1.5 - 4 * beat) * strength, 4 * wave(seconds, 3.7) * strength, (index % 2 ? 2.5 : -2.5) * strength],
    spine: [0, (index % 2 ? 2 : -2) * strength, 0],
    [armSide]: arm, [handSide]: palm,
    mouth: [mouth[0], mouth[1] - 1, 0], gills: [4 * beat * strength, .15 * strength], tail: [5 * wave(seconds, 1.9) * strength, 0],
  }
}
