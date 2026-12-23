/** Free everything that an item holds on the graphics card. Whatever is shared comes back with its next use. */
const texturesOf = material => [
  ...Object.values(material), ...Object.values(material.uniforms ?? {}).map(uniform => uniform?.value),
].filter(value => value?.isTexture)

export function free(root) {
  root.traverse(part => {
    for (const material of [part.material ?? []].flat()) {
      for (const texture of texturesOf(material)) texture.dispose()
      material.dispose()
    }
    part.geometry?.dispose()
    part.skeleton?.dispose()
    part.dispose?.()
  })
}
