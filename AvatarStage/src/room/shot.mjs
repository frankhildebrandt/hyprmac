/** Photograph the wall and a room without everything that stands in it, exactly as the last picture showed them. */
import { FramebufferTexture, LinearFilter, NormalBlending, Object3D, Vector2 } from 'three'

const isDrawable = part => part.isMesh || part.isPoints || part.isLine || part.isSprite

/** Hide everything outside the kept parts. Lights stay, because the room needs them. */
export function hideOthers(scene, kept) {
  const hidden = []
  const visit = part => {
    if (!part.visible || kept.includes(part)) return
    if (isDrawable(part)) hidden.push(part)
    part.children.forEach(visit)
  }
  visit(scene)
  for (const part of hidden) part.visible = false
  return () => { for (const part of hidden) part.visible = true }
}

/**
 * The uniforms of the wall receive the picture and the camera that took it. prepare runs while the others are
 * hidden. A room appears with its fog.
 */
export function photographer(renderer, scene, camera) {
  const size = new Vector2()
  let picture

  function sized() {
    renderer.getDrawingBufferSize(size)
    if (picture?.image.width === size.x && picture.image.height === size.y) return picture
    picture?.dispose()
    picture = new FramebufferTexture(size.x, size.y)
    picture.minFilter = picture.magFilter = LinearFilter
    return picture
  }

  return (kept, { picture: shown, view }, prepare, room) => {
    const { fog } = scene, show = hideOthers(scene, room ? [...kept, room] : kept)
    scene.fog = room?.fog ?? null
    try {
      prepare()
      renderer.render(scene, camera)
      renderer.copyFramebufferToTexture(sized())
    } finally {
      scene.fog = fog
      show()
    }
    shown.value = picture
    view.value.multiplyMatrices(camera.projectionMatrix, camera.matrixWorldInverse)
  }
}

const coverage = .5

/** Protect visible surfaces without giving beams, shadows or custom effects a solid silhouette. */
function needsOutline(material) {
  const surface = material.isMeshBasicMaterial || material.isMeshStandardMaterial
    || material.isMeshLambertMaterial || material.isMeshPhongMaterial
  return surface && material.transparent && !material.depthWrite && material.depthTest && material.colorWrite
    && material.blending === NormalBlending && !material.transmission && material.opacity >= coverage
}

/**
 * Rebuild just the depth of the presenters and props. Cut out the faint parts of translucent surfaces
 * and skip the extra views that mirrors and transmissive materials take of the complete scene.
 */
function depthOnly(actors) {
  const materials = new Set(), outlines = new Map(), mirrors = new Map(), glass = new Map()
  actors.traverseVisible(part => {
    if (!isDrawable(part)) return
    if (part.onBeforeRender !== Object3D.prototype.onBeforeRender) mirrors.set(part, part.onBeforeRender)
    for (const material of Array.isArray(part.material) ? part.material : [part.material]) {
      if (material.colorWrite) materials.add(material)
      if (part.isMesh && needsOutline(material)) outlines.set(material, material.alphaTest)
      if (material.transmission > 0) glass.set(material, material.transmission)
    }
  })
  for (const material of materials) material.colorWrite = false
  for (const [material, threshold] of outlines) {
    material.depthWrite = true
    if (material.map || material.alphaMap || material.vertexColors) material.alphaTest = Math.max(coverage, threshold)
  }
  for (const material of glass.keys()) material.transmission = 0
  for (const part of mirrors.keys()) part.onBeforeRender = Object3D.prototype.onBeforeRender
  return () => {
    for (const material of materials) material.colorWrite = true
    for (const [material, threshold] of outlines) {
      material.depthWrite = false
      material.alphaTest = threshold
    }
    for (const [material, amount] of glass) material.transmission = amount
    for (const [part, reflect] of mirrors) part.onBeforeRender = reflect
  }
}

/** Finish the depth buffer before drawing even the opaque chart bars, regardless of material order. */
function occlude(renderer, scene, camera, actors) {
  const { background } = scene
  const restore = depthOnly(actors), show = hideOthers(scene, [actors])
  try {
    scene.background = null
    renderer.clearDepth()
    renderer.render(scene, camera)
  } finally {
    scene.background = background
    show()
    restore()
  }
}

/** Only the display and overlays may paint over the room. Keep all other depth relations in the first picture. */
export function present(renderer, scene, camera, actors, presentation) {
  if (!presentation) return renderer.render(scene, camera)
  const { autoClear, shadowMap } = renderer, { autoUpdate } = shadowMap
  try {
    presentation.visible = false
    renderer.render(scene, camera)
    renderer.autoClear = shadowMap.autoUpdate = false
    occlude(renderer, scene, camera, actors)
    presentation.visible = true
    renderer.render(presentation, camera)
  } finally {
    presentation.visible = true
    renderer.autoClear = autoClear
    shadowMap.autoUpdate = autoUpdate
  }
}
