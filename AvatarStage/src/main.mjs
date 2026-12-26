/** Page entry. HyprAvatar calls show with every new state and still for a single picture. */
import { completeOutfits } from './cards/outfit.mjs'
import { cutter, step } from './cut.mjs'
import { encoderOf } from './film/encoder.mjs'
import { film } from './film/film.mjs'
import { pages } from './film/page.mjs'
import { loadingSign } from './loading.mjs'
import { faces } from './motion/faces.mjs'
import { output } from './output.mjs'
import { arrival } from './presenter/live.mjs'
import { stage } from './stage.mjs'

const canvas = document.querySelector('canvas'), waitFor = loadingSign(document.querySelector('#loading'))

/** Tell HyprAvatar which add-on failed and why. The source "stage 7" stands for the seventh scene. */
const report = (source, error) =>
  globalThis.webkit?.messageHandlers.problem.postMessage({ source, message: String(error?.message ?? error) })

/** The number of the scene that HyprAvatar has sent last, and the last one that failed. */
let scene, failed

/** One report for each scene is enough, and nobody asks for an earlier one any more. */
function fail(number, error) {
  if (number !== scene || number === failed) return
  failed = number
  report(`stage ${number}`, error)
}

const measured = (source, size) => globalThis.webkit?.messageHandlers.size?.postMessage({ source, size })

const live = stage(canvas, report, measured)
/** Seconds that cuts have skipped. */
let skipped = 0
const now = () => performance.now() / 1000 + skipped

/** The movements of the person whom the figure mirrors. They are not part of the state, because they change all the time. */
const face = faces('avatar://stage/face', movement => live.follow(movement, now()))

/** The window shows the whole picture of the camera while there is one. */
function fit() {
  if (!onAir.isRunning) live.resize(innerWidth, innerHeight, Math.min(devicePixelRatio, 2))
}

/** An add-on that never arrives may hold up a cut only for this time. */
const patience = 5
const pause = seconds => new Promise(done => setTimeout(done, seconds * 1000))
const scenes = cutter({ ...live, draw, settled: () => Promise.race([live.settled(), pause(patience)]) })

/** Set during a cut. The last picture stays until it is over. */
let cutting
let drawn = 0
function draw(time) {
  drawn = time
  live.draw(time)
}

/** Draw what is due now. The last picture stays during a cut or after a fault. */
function refresh() {
  if (cutting) return
  try { draw(now()) } catch (error) { fail(scene, error) }
}

/** The next picture is due even if this one fails. A film and a camera have their own clocks. */
function loop() {
  if (!globalThis.avatar.running) return
  requestAnimationFrame(loop)
  if (!onAir.isRunning) refresh()
}

const passOn = message => webkit.messageHandlers.output.postMessage(message)

/** The picture for BetterCam. HyprAvatar answers when it has passed a packet on. */
const onAir = output(canvas, {
  draw: refresh,
  send: ({ setup, isKey, data }) => passOn({ setup: setup?.toBase64(), isKey, data: data.toBase64() }),
  fail(error) {
    fit()
    passOn({ fault: String(error?.message ?? error) }).catch(() => {})
  },
})
addEventListener(arrival, onAir.arrive)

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
  face.set(state.mirror)
  while (cutting) await cutting
  const time = now(), isCut = scenes.isCut(state)
  let shown
  try {
    if (drawn) catchUp(time)
  } finally {
    shown = waitFor(scenes.show(state, time))
  }
  if (isCut) await cut(shown)
  await shown
  draw(now())
}

/** Go on at the time that the stage has reached. A cut that fails does not block later changes. */
function cut(shown) {
  const done = shown.then(end => { skipped += Math.max(0, end - now()) })
  cutting = Promise.allSettled([done]).then(() => { cutting = undefined })
  return cutting
}

/** An older change has usually come to rest, and going back further would hold up the page with more pictures. */
const longest = 6

/** Go through the time without a drawing loop, because one change can only begin when another has ended. */
function catchUp(time) {
  for (let missed = Math.max(drawn, time - longest) + step; missed < time; missed += step) live.draw(missed)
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
  /** HyprAvatar does not wait for the change, so a failure has its own way back. */
  show(state, number) {
    scene = number
    show(state).catch(error => fail(number, error))
  },
  /** The mouth shapes that the microphone hears right now. They are not part of the state, because they change all the time. */
  hear(visemes) { live.hear(visemes, now()) },
  start() {
    addEventListener('resize', fit)
    fit()
    this.running = true
    loop()
  },
  output: {
    /** Send a picture of this size for every tick until stop. */
    start(format) {
      live.resize(format.width, format.height)
      onAir.start(format)
    },
    tick: onAir.tick,
    stop() {
      onAir.stop()
      fit()
    },
  },
  /** The current picture as a PNG data URL. */
  async picture() {
    while (cutting) await cutting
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
