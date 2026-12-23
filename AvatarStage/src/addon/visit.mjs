/** Let an item stand on the stage for a moment that no picture shows. */

/** Show all parts, also those that are hidden or outside of the picture. Hidden lights stay off, because their number changes the shaders. */
function revealed(scene, work) {
  const last = []
  scene.traverse(part => {
    if (part.isLight) return
    last.push([part, part.visible, part.frustumCulled])
    part.visible = true
    part.frustumCulled = false
  })
  try {
    return work()
  } finally {
    for (const [part, visible, frustumCulled] of last) Object.assign(part, { visible, frustumCulled })
  }
}

/** The predecessor leaves for the item, together with the fog that it may have brought along. */
export const visitor = (scene, root, predecessor) => work => {
  const { fog } = scene
  if (predecessor) scene.fog = null
  scene.add(root)
  try {
    return revealed(scene, () => {
      if (predecessor) predecessor.visible = false
      return work()
    })
  } finally {
    root.removeFromParent()
    scene.fog = fog
  }
}
