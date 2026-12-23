/**
 * The spoken words at the lower edge of the picture. They light up one after the other. If the figure stands
 * near an edge, they stand beside it.
 */
import { Group, MathUtils, Mesh, MeshBasicMaterial, PlaneGeometry } from 'three'
import { liveTexture } from '../live.mjs'
import { follow } from '../follow.mjs'
import { font, ink } from '../cards/style.mjs'
import { fit, leading } from '../cards/text.mjs'

const { degToRad, smoothstep } = MathUtils
const width = 1720, height = 420, foot = 30, size = 62
/** The largest text in a wide window, beside the figure and in a narrow window. */
const layouts = { wide: { width: 1560, lines: 2 }, beside: { width: 1060, lines: 2 }, narrow: { width: 940, lines: 4 } }
/** The height of a window that a text of two lines takes at its lower edge. */
export const footing = aspect => heightAt(aspect) * (foot + 54 + 2 * size * leading) / height + .012
/** The height of the plate as a share of the height of the window. */
const heightAt = aspect => Math.min(.29, (aspect < 1 ? 1.62 : .96) * aspect * height / width)

/** The share of the window that the words need beside the figure. */
const enough = .58

function plate(context, { lines, size }) {
  const wide = Math.max(...lines.map(line => context.measureText(line).width)) + 110
  const high = lines.length * size * leading + 54, top = height - foot - high
  context.fillStyle = 'rgba(4,13,22,.78)'
  context.strokeStyle = 'rgba(70,214,255,.32)'
  context.lineWidth = 2.5
  context.beginPath()
  context.roundRect((width - wide) / 2, top, wide, high, 34)
  context.fill()
  context.stroke()
  return top + 27
}

/** The word that is spoken is bright, the coming ones wait in the background. */
function paint(context, { text, word }, layout) {
  context.clearRect(0, 0, width, height)
  const block = fit(context, text, { ...layouts[layout], size, least: 40, weight: 600 })
  context.font = font(block.size, 600)
  const top = plate(context, block)
  context.textBaseline = 'alphabetic'
  let index = 0
  block.lines.forEach((line, row) => {
    let x = (width - context.measureText(line).width) / 2
    for (const part of line.split(' ')) {
      context.fillStyle = index === word ? '#ffffff' : ink
      context.globalAlpha = index <= word ? 1 : .42
      context.fillText(part, x, top + block.size * (.92 + row * leading))
      x += context.measureText(part + ' ').width
      index++
    }
  })
  context.globalAlpha = 1
}

const browserCanvas = () => Object.assign(document.createElement('canvas'), { width, height })

export function subtitle(scene, createCanvas = browserCanvas) {
  const group = new Group()
  group.name = 'Subtitle'
  scene.add(group)
  let mesh, context, last, beside, target = 0

  function create() {
    const canvas = createCanvas(), texture = liveTexture(canvas)
    texture.anisotropy = 4
    context = canvas.getContext('2d')
    mesh = new Mesh(new PlaneGeometry(width / height, 1), new MeshBasicMaterial({
      map: texture, transparent: true, depthTest: false, depthWrite: false, toneMapped: false, fog: false,
    }))
    mesh.renderOrder = 9
    group.add(mesh)
  }

  /** The middle of the larger free side of the figure, as a share of the window from its middle. */
  function sidestep(aspect, [left, right], time) {
    const room = Math.max(1 + left, 1 - right) / 2, isBeside = aspect >= 1 && room >= enough
    if (isBeside) target = Math.sign(left + right) * (room - 1) / 2
    beside ??= follow(Number(isBeside), .8)
    beside.go(Number(isBeside), time)
    return { layout: aspect < 1 ? 'narrow' : isBeside ? 'beside' : 'wide', x: beside.at(time) * target }
  }

  /** It keeps its size, whatever the camera shows. Units are shares of the height of the window. */
  function place(camera, { presence, seconds, index }, x) {
    const high = heightAt(camera.aspect), arriving = index ? 1 : smoothstep(seconds, 0, .35)
    group.position.copy(camera.position)
    group.quaternion.copy(camera.quaternion)
    group.scale.setScalar(2 * Math.tan(degToRad(camera.fov / 2)))
    group.translateZ(-1)
    mesh.position.set(x * camera.aspect, -.5 + high / 2 + .012 - (1 - arriving) * .03, 0)
    mesh.scale.setScalar(high)
    mesh.material.opacity = arriving * presence
    group.updateMatrixWorld(true)
  }

  /** The figure reaches from its left to its right end in the picture, each from -1 to 1. */
  function draw(words, camera, figure, time) {
    group.visible = Boolean(words)
    if (!words) {
      beside = undefined
      return
    }
    if (!mesh) create()
    const { layout, x } = sidestep(camera.aspect, figure, time), key = [words.text, words.word, layout].join()
    if (key !== last) {
      paint(context, words, layout)
      mesh.material.map.needsUpdate = true
      last = key
    }
    place(camera, words, x)
  }
  return { draw }
}
