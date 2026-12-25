/** The movements of a face that BetterCam reads from the camera, one line of JSON for each. */
import { connection } from '../connection.mjs'

/** Returns a function for the next bytes, which may end anywhere. take receives every complete line. */
export function lines(take) {
  const decoder = new TextDecoder()
  let rest = ''
  return bytes => {
    const parts = (rest + decoder.decode(bytes, { stream: true })).split('\n')
    rest = parts.pop()
    for (const part of parts) take(JSON.parse(part))
  }
}

/** The camera is only on while somebody wants to be mirrored. */
export function faces(url, take, options) {
  let stop
  function set(isWanted) {
    if (Boolean(isWanted) === Boolean(stop)) return
    stop = stop ? stop() : connection(url, () => ({ read: lines(take), close() {} }), options)
  }
  return { set }
}
