/** Page entry. HyprAvatar calls show with every new state and still for a single picture. */
import { stage } from './stage.mjs'

const canvas = document.querySelector('canvas')
const live = stage(canvas)
const now = () => performance.now() / 1000

const fit = () => live.resize(innerWidth, innerHeight, Math.min(devicePixelRatio, 2))

function loop() {
  live.draw(now())
  requestAnimationFrame(loop)
}

globalThis.avatar = {
  show(state) { live.show(state, now()) },
  start() {
    addEventListener('resize', fit)
    fit()
    loop()
  },
  /** Draw states at fixed times, then return the last picture as a PNG data URL. */
  still(states, seconds, width, height) {
    live.resize(width, height)
    for (const [state, time] of states) {
      live.draw(time)
      live.show(state, time)
    }
    live.draw(seconds)
    return canvas.toDataURL('image/png')
  },
}
