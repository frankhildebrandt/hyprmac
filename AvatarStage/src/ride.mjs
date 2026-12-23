/** A slow camera ride for talks. It shows the depth of the room and keeps everyone in the picture. */
import { follow } from './follow.mjs'

const wave = (time, period, shift) => Math.sin(2 * Math.PI * (time / period + shift))

export function ride() {
  const strength = follow(0, 4)

  /** Turn a framing a little around its middle. A flat photo would slip away under the feet, so it stands still. */
  function along(view, time, hasPhoto) {
    const amount = hasPhoto ? 0 : strength.at(time)
    if (!amount) return view
    return {
      ...view,
      side: view.side + amount * (2.1 * wave(time, 47, 0) + .7 * wave(time, 29, .3)),
      above: view.above + amount * .7 * wave(time, 37, .1),
      distance: view.distance * (1 + amount * .012 * wave(time, 31, .6)),
    }
  }
  return { go: (isOn, time) => strength.go(Number(isOn), time), along }
}
