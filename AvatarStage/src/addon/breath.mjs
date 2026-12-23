/** Let the stage draw its pictures during long work. */

/** WebKit may otherwise drop a channel before its message arrives. */
const channels = new Set()

/** A covered window gets a timer only once a second, but messages at once. */
function message(resolve) {
  const channel = new MessageChannel(), { port1, port2 } = channel
  channels.add(channel)
  port1.onmessage = () => {
    port1.close()
    channels.delete(channel)
    resolve()
  }
  port2.postMessage(null)
}

/** The timer helps if the window is covered before its next picture. */
function picture(resolve) {
  requestAnimationFrame(resolve)
  setTimeout(resolve, 100)
}

const isWatched = () => globalThis.document?.visibilityState === 'visible'

/** Continue after the next picture, or at once if nobody sees it. */
export const breath = () => new Promise(resolve => (isWatched() ? picture : message)(() => resolve()))

/** Wait for some milliseconds, but only while somebody watches. */
export async function rest(duration) {
  const end = performance.now() + duration
  while (isWatched() && performance.now() < end) await breath()
}
