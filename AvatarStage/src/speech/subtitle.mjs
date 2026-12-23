/** The spoken words at the lower edge of the picture. They light up one after the other. */
import { CanvasTexture, Group, MathUtils, Mesh, MeshBasicMaterial, PlaneGeometry, SRGBColorSpace } from 'three'
import { font, ink } from '../cards/style.mjs'
import { fit, leading } from '../cards/text.mjs'

const { degToRad, smoothstep } = MathUtils
const width = 1720, height = 420, foot = 30, size = 62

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
function paint(context, { text, word, isNarrow }) {
  context.clearRect(0, 0, width, height)
  const block = fit(context, text, { width: isNarrow ? 940 : width - 160, lines: isNarrow ? 4 : 2, size, least: 40, weight: 600 })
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
  let mesh, context, last

  function create() {
    const canvas = createCanvas(), texture = new CanvasTexture(canvas)
    texture.colorSpace = SRGBColorSpace
    texture.anisotropy = 4
    context = canvas.getContext('2d')
    mesh = new Mesh(new PlaneGeometry(width / height, 1), new MeshBasicMaterial({
      map: texture, transparent: true, depthTest: false, depthWrite: false, toneMapped: false, fog: false,
    }))
    mesh.renderOrder = 9
    group.add(mesh)
  }

  /** It keeps its size, whatever the camera shows. Units are shares of the height of the window. */
  function place(camera, { presence, seconds, index }, isNarrow) {
    const high = Math.min(.29, (isNarrow ? 1.62 : .96) * camera.aspect * height / width)
    const arriving = index ? 1 : smoothstep(seconds, 0, .35)
    group.position.copy(camera.position)
    group.quaternion.copy(camera.quaternion)
    group.scale.setScalar(2 * Math.tan(degToRad(camera.fov / 2)))
    group.translateZ(-1)
    mesh.position.set(0, -.5 + high / 2 + .012 - (1 - arriving) * .03, 0)
    mesh.scale.setScalar(high)
    mesh.material.opacity = arriving * presence
    group.updateMatrixWorld(true)
  }

  function draw(words, camera) {
    group.visible = Boolean(words)
    if (!words) return
    if (!mesh) create()
    const isNarrow = camera.aspect < 1, key = [words.text, words.word, isNarrow].join()
    if (key !== last) {
      paint(context, { ...words, isNarrow })
      mesh.material.map.needsUpdate = true
      last = key
    }
    place(camera, words, isNarrow)
  }
  return { draw }
}
