/** Page entry. HyprAvatar calls show with every new state and still for a single picture. */
import { completeOutfits } from './cards/outfit.mjs'
import { encoderOf } from './film/encoder.mjs'
import { film } from './film/film.mjs'
import { pages } from './film/page.mjs'
import { loadingSign } from './loading.mjs'
import { stage } from './stage.mjs'

const canvas = document.querySelector('canvas'), waitFor = loadingSign(document.querySelector('#loading'))

/** Tell HyprAvatar which add-on failed and why. */
const report = (source, error) =>
  globalThis.webkit?.messageHandlers.problem.postMessage({ source, message: String(error?.message ?? error) })

const measured = (source, size) => globalThis.webkit?.messageHandlers.size?.postMessage({ source, size })

const live = stage(canvas, report, measured)
const now = () => performance.now() / 1000

const fit = () => live.resize(innerWidth, innerHeight, Math.min(devicePixelRatio, 2))

let drawn = 0
function draw(time) {
  drawn = time
  live.draw(time)
}

/** The next picture is due even if this one fails. A film has its own clock. */
function loop() {
  if (!globalThis.avatar.running) return
  requestAnimationFrame(loop)
  draw(now())
}

/** A movie needs a moment to find the picture of this time. */
async function complete(time) {
  draw(time)
  await live.settled()
  draw(time)
}

/**
 * A covered window has no drawing loop. The new state still starts from where the last one would be
 * by now, and changes begin as soon as everything has loaded.
 */
async function show(state) {
  const time = now()
  try {
    if (drawn) catchUp(time)
  } finally {
    live.show(state, time)
  }
  await waitFor(live.settled())
  draw(now())
}

/** Go through the time without a drawing loop, because one change can only begin when another has ended. */
function catchUp(time) {
  for (let missed = Math.max(drawn, time - 6) + .3; missed < time; missed += .3) live.draw(missed)
}

const camera = film(live, encoderOf(canvas)), page = pages()

globalThis.avatar = {
  running: false,
  film: {
    measure: live.measure,
    /** Fails if a file of this design is missing. */
    check: async design => (await completeOutfits()(JSON.stringify(design))).dispose(),
    open(state, format) {
      globalThis.avatar.running = false
      return camera.open(state, format)
    },
    shoot: camera.shoot,
    finish: camera.finish,
    /** One slide as a picture with its words. The stage itself does not appear and can rest. */
    page(display) {
      globalThis.avatar.running = false
      return page(display)
    },
  },
  show(state) { show(state) },
  /** The mouth shapes that the microphone hears right now. They are not part of the state, because they change all the time. */
  hear(visemes) { live.hear(visemes, now()) },
  start() {
    addEventListener('resize', fit)
    fit()
    this.running = true
    loop()
  },
  /** The current picture as a PNG data URL. */
  async picture() {
    const time = now()
    catchUp(time)
    await complete(time)
    return canvas.toDataURL('image/png')
  },
  /** Draw states at fixed times, then return the last picture as a PNG data URL. */
  async still(states, seconds, width, height) {
    live.resize(width, height)
    for (const [state, time] of states) {
      draw(time)
      live.show(state, time)
      await live.settled()
      draw(time)
    }
    await complete(seconds)
    return canvas.toDataURL('image/png')
  },
}
