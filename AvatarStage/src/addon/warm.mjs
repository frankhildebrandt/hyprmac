/**
 * Bring an item to the graphics card before anybody sees it: its textures one by one, so that the stage keeps
 * moving, then all shaders by drawing it once for every light. Without it the first picture of a large room takes a second.
 */
import { Group, Vector4 } from 'three'
import { texturesOf } from './free.mjs'

/** WebKit may otherwise drop a channel before its message arrives. */
const channels = new Set()

/** Let the stage draw. A covered window gets a timer only once a second, but messages at once. */
function pause() {
  const channel = new MessageChannel(), { port1, port2 } = channel
  channels.add(channel)
  return new Promise(resolve => {
    port1.onmessage = () => {
      port1.close()
      channels.delete(channel)
      resolve()
    }
    port2.postMessage(null)
  })
}

/** Show all parts, also those that are hidden or outside of the picture. Hidden lights stay off, because their number changes the shaders. */
function reveal(scene) {
  const last = []
  scene.traverse(part => {
    if (part.isLight) return
    last.push([part, part.visible, part.frustumCulled])
    part.visible = true
    part.frustumCulled = false
  })
  return () => { for (const [part, visible, frustumCulled] of last) Object.assign(part, { visible, frustumCulled }) }
}

/** Each rehearsal calls a function with another number of lamps, because each one needs other shaders. */
export function warmer(renderer, scene, camera, rehearsals = [draw => draw()]) {
  const area = new Vector4()

  /** One point of the picture is enough. The next picture of the stage replaces it. */
  function drawPoint() {
    const isCut = renderer.getScissorTest()
    renderer.getScissor(area)
    renderer.setScissor(0, 0, 1, 1)
    renderer.setScissorTest(true)
    try {
      renderer.render(scene, camera)
    } finally {
      renderer.setScissor(area)
      renderer.setScissorTest(isCut)
    }
  }

  /** The whole stage takes part, because the lights of the item change its shaders too. Whatever leaves for the item stays away. */
  function visit(root, predecessor, rehearse) {
    scene.add(root)
    const conceal = reveal(scene)
    predecessor.visible = false
    try {
      rehearse(drawPoint)
    } finally {
      conceal()
      root.removeFromParent()
    }
  }

  return async (root, predecessor = new Group()) => {
    for (const texture of texturesOf(root)) {
      renderer.initTexture(texture)
      await pause()
    }
    for (const rehearse of rehearsals) {
      visit(root, predecessor, rehearse)
      await pause()
    }
  }
}
