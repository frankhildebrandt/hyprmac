/** Photograph the wall and a room without everything that stands in it, exactly as the last picture showed them. */
import { FramebufferTexture, LinearFilter, Vector2 } from 'three'

const isDrawable = part => part.isMesh || part.isPoints || part.isLine || part.isSprite

/**
 * Keep the lights. For a live room the spotlights also need the shadow casters. Their shadow materials
 * still write to the shadow maps while their regular materials leave the room picture untouched.
 */
export function hideOthers(scene, kept, keepShadows = false) {
  const hidden = [], casters = new Map()
  const visit = part => {
    if (!part.visible || kept.includes(part)) return
    if (keepShadows && part.castShadow && isDrawable(part)) {
      for (const material of Array.isArray(part.material) ? part.material : [part.material]) {
        casters.set(material, { colorWrite: material.colorWrite, depthWrite: material.depthWrite })
      }
    } else if (isDrawable(part)) hidden.push(part)
    part.children.forEach(visit)
  }
  visit(scene)
  for (const part of hidden) part.visible = false
  for (const material of casters.keys()) material.colorWrite = material.depthWrite = false
  return () => {
    for (const part of hidden) part.visible = true
    for (const [material, writes] of casters) Object.assign(material, writes)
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

/** Draw a tight room first. Everyone on stage then shares depth with the display, including pointing hands. */
export function present(renderer, scene, camera, scenery) {
  if (!scenery) return renderer.render(scene, camera)
  const { autoClear, shadowMap } = renderer, { autoUpdate } = shadowMap
  const { background } = scene
  const show = hideOthers(scene, scenery, true)
  try {
    renderer.render(scene, camera)
  } finally {
    show()
  }
  const room = []
  for (const root of scenery) root.traverseVisible(part => { if (isDrawable(part)) room.push(part) })
  try {
    for (const part of room) part.visible = false
    scene.background = null
    renderer.autoClear = shadowMap.autoUpdate = false
    renderer.clearDepth()
    renderer.render(scene, camera)
  } finally {
    for (const part of room) part.visible = true
    scene.background = background
    renderer.autoClear = autoClear
    shadowMap.autoUpdate = autoUpdate
  }
}
