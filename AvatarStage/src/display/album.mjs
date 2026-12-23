/** Lets several pictures load like one, so that a card appears only when all of them are there. */
const separator = '\n'

export const albumOf = sources => sources.join(separator)

export const album = load => async (name, fail) => {
  const sources = name.split(separator)
  if (sources.length === 1) return load(name, fail)
  const results = await Promise.allSettled(sources.map(source => load(source, fail)))
  const textures = results.flatMap(({ value }) => value ?? []), dispose = () => textures.forEach(texture => texture.dispose())
  const missing = results.findIndex(({ reason }) => reason)
  if (missing < 0) return { images: textures.map(({ image }) => image), dispose }
  dispose()
  throw Object.assign(results[missing].reason, { source: sources[missing] })
}
