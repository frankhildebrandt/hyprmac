/** Photograph the wall and a room without everything that stands in it, exactly as the last picture showed them. */
import { FramebufferTexture, LinearFilter, NormalBlending, Object3D, Vector2 } from 'three'

/** What the renderer draws. */
export const isDrawable = part => part.isMesh || part.isPoints || part.isLine || part.isSprite

/** Hide everything outside the kept parts. Lights stay, because the room needs them. */
export function hideOthers(scene, kept, keepNestedLights = false) {
  const hidden = [], masks = new Map()
  const visit = part => {
    if (!part.visible || kept.includes(part)) return
    if (isDrawable(part)) {
      if (keepNestedLights && part.children.length) masks.set(part, part.layers.mask)
      else hidden.push(part)
    }
    part.children.forEach(visit)
  }
  visit(scene)
  for (const part of hidden) part.visible = false
  for (const part of masks.keys()) part.layers.disableAll()
  return () => {
    for (const part of hidden) part.visible = true
    for (const [part, mask] of masks) part.layers.mask = mask
  }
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
 * Draw only depth, skipping the extra views that mirrors and transmissive materials take.
 * For the actors, also protect the outlines of translucent surfaces in front of the glass.
 */
function depthOnly(root, protectOutlines) {
  const materials = new Set(), outlines = new Map(), mirrors = new Map(), glass = new Map()
  root.traverseVisible(part => {
    if (!isDrawable(part)) return
    if (part.onBeforeRender !== Object3D.prototype.onBeforeRender) mirrors.set(part, part.onBeforeRender)
    for (const material of Array.isArray(part.material) ? part.material : [part.material]) {
      if (material.colorWrite) materials.add(material)
      if (protectOutlines && part.isMesh && needsOutline(material)) outlines.set(material, material.alphaTest)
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

/**
 * Start with the depth of the actors for the display. For particles, add the room's depth back
 * beside the glass without clearing the depth of the glass itself.
 */
function occlude(renderer, scene, camera, root, overlays) {
  const { background } = scene
  const restore = depthOnly(root, !overlays), show = hideOthers(scene, [root, overlays])
  try {
    scene.background = null
    if (!overlays) renderer.clearDepth()
    renderer.render(scene, camera)
  } finally {
    scene.background = background
    show()
    restore()
  }
}

/** Room housings need the lights, fog and environment of the scene in the foreground pass. */
function illuminated(renderer, scene, camera, display) {
  const { background } = scene, show = hideOthers(scene, [display], true)
  try {
    scene.background = null
    renderer.render(scene, camera)
  } finally {
    scene.background = background
    show()
  }
}

/** Draw the glass before particles, with the room still obscuring any particles behind its walls. */
export function present(renderer, scene, camera, actors, presentation, particleDepth, litDisplay = false) {
  if (!presentation) return renderer.render(scene, camera)
  const { autoClear, shadowMap } = renderer, { autoUpdate } = shadowMap
  try {
    presentation.visible = false
    renderer.render(scene, camera)
    renderer.autoClear = shadowMap.autoUpdate = false
    occlude(renderer, scene, camera, actors)
    presentation.visible = true
    const display = particleDepth ? particleDepth.display : presentation
    if (litDisplay) illuminated(renderer, scene, camera, display)
    else renderer.render(display, camera)
    if (!particleDepth) return
    particleDepth.display.visible = false
    occlude(renderer, scene, camera, particleDepth.room, presentation)
  } finally {
    if (particleDepth) particleDepth.display.visible = true
    presentation.visible = true
    renderer.autoClear = autoClear
    shadowMap.autoUpdate = autoUpdate
  }
}
