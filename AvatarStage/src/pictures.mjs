/** Load the requested picture and free every texture that nobody shows any more. */
import { loadTexture } from './texture.mjs'

export function pictures(report, load = loadTexture) {
  const textures = new Set()
  let wanted, ready, loading

  async function fetch(source) {
    try {
      const texture = await load(source)
      if (source !== wanted || ready) return texture.dispose()
      ready = texture
      textures.add(texture)
    } catch (error) {
      if (source === wanted) report(source, error)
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

  return { use, release, get: source => source === wanted ? ready : undefined, settled: () => loading }
}
