/** Free everything that an item holds on the graphics card. Whatever is shared comes back with its next use. */
const materialsOf = part => [part.material ?? []].flat()
const usedBy = material => [
  ...Object.values(material), ...Object.values(material.uniforms ?? {}).map(uniform => uniform?.value),
].filter(value => value?.isTexture)

/** Every texture of an item once. */
export function texturesOf(root) {
  const textures = new Set()
  root.traverse(part => materialsOf(part).flatMap(usedBy).forEach(texture => textures.add(texture)))
  return textures
}

export function free(root) {
  for (const texture of texturesOf(root)) texture.dispose()
  root.traverse(part => {
    for (const material of materialsOf(part)) material.dispose()
    part.geometry?.dispose()
    part.skeleton?.dispose()
    part.dispose?.()
  })
}
