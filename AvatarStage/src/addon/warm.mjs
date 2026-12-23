/**
 * Bring an item to the graphics card before anybody sees it, in portions that leave the stage enough time for
 * its pictures: the textures one by one, then the shaders, which WebKit builds in the background, and at last
 * every part once. Without it the first picture of a large room takes seconds.
 */
import { Object3D, Vector4, WebGLRenderTarget } from 'three'
import { breath } from './breath.mjs'
import { texturesOf } from './free.mjs'
import { visitor } from './visit.mjs'

/** The time of a picture that a portion may take, in milliseconds. */
const portion = 5

const isDrawable = part => part.isMesh || part.isPoints || part.isLine || part.isSprite

/** A mirror and thick glass draw the stage into a picture of their own, which needs other shaders than the screen. */
const isMirror = part => part.onBeforeRender !== Object3D.prototype.onBeforeRender || part.material?.transmission > 0

function drawablesOf(root) {
  const parts = []
  root.traverse(part => { if (isDrawable(part)) parts.push(part) })
  return parts
}

/** Take as many parts off the list as fit into the portion. */
function take(parts, work) {
  const end = performance.now() + portion
  do work(parts.pop())
  while (parts.length && performance.now() < end)
}

/** Leave only the mirrors in the picture and what show adds to them. */
function alone(parts, work) {
  const others = parts.filter(part => !isMirror(part)), masks = others.map(part => part.layers.mask)
  const hide = part => { if (!isMirror(part)) part.layers.mask = 0 }
  others.forEach(hide)
  try {
    work((part, draw) => {
      part.layers.enable(0)
      draw()
      hide(part)
    })
  } finally {
    others.forEach((part, i) => { part.layers.mask = masks[i] })
  }
}

export function warmer(renderer, scene, camera) {
  const area = new Vector4(), mirrored = new WebGLRenderTarget(1, 1)

  /** One point of the picture is enough. The next picture of the stage replaces it. The question for errors waits until it is there. */
  function drawPoint() {
    const isCut = renderer.getScissorTest()
    renderer.getScissor(area)
    renderer.setScissor(0, 0, 1, 1)
    renderer.setScissorTest(true)
    try {
      renderer.render(scene, camera)
      renderer.getContext().getError()
    } finally {
      renderer.setScissor(area)
      renderer.setScissorTest(isCut)
    }
  }

  function compile(parts, target) {
    renderer.setRenderTarget(target)
    try {
      renderer.compile({ traverseVisible() {}, traverse: visit => take(parts, visit) }, camera, scene)
    } finally {
      renderer.setRenderTarget(null)
    }
  }

  const draw = (parts, all) => alone(all, show => take(parts, part => show(part, drawPoint)))
  const isBuilt = () => renderer.info.programs.every(program => program.isReady())

  /** The whole stage takes part, because the lights and the fog of an item change all shaders. */
  return async (root, predecessor) => {
    const visit = visitor(scene, root, predecessor), all = visit(() => drawablesOf(scene))
    async function inPortions(work) {
      const parts = [...all]
      while (parts.length) {
        visit(() => work(parts, all))
        await breath()
      }
    }
    for (const texture of texturesOf(root)) {
      renderer.initTexture(texture)
      await breath()
    }
    await inPortions(parts => compile(parts, null))
    if (drawablesOf(root).some(isMirror)) await inPortions(parts => compile(parts, mirrored))
    while (!isBuilt()) await breath()
    await inPortions(draw)
  }
}
