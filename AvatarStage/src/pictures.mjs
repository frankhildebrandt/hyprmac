/** Load the requested picture and free every texture that nobody shows any more. */
import { loadTexture } from './texture.mjs'

export function pictures(report, load = loadTexture) {
  const textures = new Set()
  let wanted, ready, loading

  async function fetch(source) {
    try {
      const texture = await load(source, error => report(source, error))
      if (source !== wanted || ready) return texture.dispose()
      ready = texture
      textures.add(texture)
    } catch (error) {
      if (source === wanted) report(error.source ?? source, error)
    }
  }

  function use(source) {
    if (source === wanted) return
    wanted = source
    ready = undefined
    if (source) loading = Promise.all([loading, fetch(source)])
  }

  function release(isShown) {
    for (const texture of textures) {
      if (texture === ready || isShown(texture)) continue
      texture.dispose()
      textures.delete(texture)
    }
  }

  /** Every loaded movie shows its picture of this time. One that makes way goes on as before. */
  function play(time, loops) {
    if (ready) ready.loops = loops
    for (const texture of textures) {
      if (!texture.play) continue
      texture.start ??= time
      texture.play(time - texture.start, texture.loops)
    }
  }

  /** The stage has moved on by these seconds, but the movies have not. */
  function postpone(seconds) {
    for (const texture of textures) if (texture.start !== undefined) texture.start += seconds
  }

  /** Wait until everything has loaded. The answer tells whether a movie has a picture that nobody has seen yet. */
  async function settled() {
    await loading
    const late = await Promise.all([...textures].map(texture => texture.settled?.()))
    return late.some(Boolean)
  }

  return { use, release, play, postpone, get: source => source === wanted ? ready : undefined, settled }
}
