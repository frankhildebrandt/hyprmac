/** Photograph the wall and a room without everything that stands in it, exactly as the last picture showed them. */
import { FramebufferTexture, LinearFilter, Vector2 } from 'three'

const isDrawable = part => part.isMesh || part.isPoints || part.isLine || part.isSprite

/** Hide everything that is drawn outside of the kept parts. Lights stay, because the room needs them. */
export function hideOthers(scene, kept) {
  const hidden = []
  const visit = part => {
    if (kept.includes(part)) return
    if (isDrawable(part) && part.visible) hidden.push(part)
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

/** A floating display may extend through a wall. Keep the room's depth for the figure and props. */
export function present(renderer, scene, camera, foreground) {
  if (!foreground?.visible) return renderer.render(scene, camera)
  const { autoClear, shadowMap } = renderer, { autoUpdate } = shadowMap
  try {
    foreground.visible = false
    renderer.render(scene, camera)
    foreground.visible = true
    renderer.autoClear = shadowMap.autoUpdate = false
    renderer.clearDepth()
    renderer.render(foreground, camera)
  } finally {
    foreground.visible = true
    renderer.autoClear = autoClear
    shadowMap.autoUpdate = autoUpdate
  }
}
