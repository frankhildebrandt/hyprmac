/** Page entry. HyprAvatar calls show with every new state and still for a single picture. */
import { stage } from './stage.mjs'

const canvas = document.querySelector('canvas')

/** Tell HyprAvatar which add-on failed and why. */
const report = (source, error) =>
  globalThis.webkit?.messageHandlers.problem.postMessage({ source, message: String(error?.message ?? error) })

const live = stage(canvas, report)
const now = () => performance.now() / 1000

const fit = () => live.resize(innerWidth, innerHeight, Math.min(devicePixelRatio, 2))

function loop() {
  live.draw(now())
  requestAnimationFrame(loop)
}

/** A movie needs a moment to find the picture of this time. */
async function complete(time) {
  live.draw(time)
  await live.settled()
  live.draw(time)
}

/** A covered window has no drawing loop. Changes still begin as soon as everything has loaded. */
async function show(state) {
  live.show(state, now())
  await live.settled()
  live.draw(now())
}

globalThis.avatar = {
  running: false,
  show(state) { show(state) },
  start() {
    addEventListener('resize', fit)
    fit()
    this.running = true
    loop()
  },
  /** The current picture as a PNG data URL. */
  async picture() {
    await complete(now())
    return canvas.toDataURL('image/png')
  },
  /** Draw states at fixed times, then return the last picture as a PNG data URL. */
  async still(states, seconds, width, height) {
    live.resize(width, height)
    for (const [state, time] of states) {
      live.draw(time)
      live.show(state, time)
      await live.settled()
      live.draw(time)
    }
    await complete(seconds)
    return canvas.toDataURL('image/png')
  },
}
