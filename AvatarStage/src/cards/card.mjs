/** One card on its own canvas. It is painted again only while something on it moves. */
import { CanvasTexture, SRGBColorSpace } from 'three'
import { entries, face } from './face.mjs'
import { moment } from './moment.mjs'
import { height, width } from './style.mjs'

const browserCanvas = () => Object.assign(document.createElement('canvas'), { width, height })

export function card(createCanvas = browserCanvas, paint = face) {
  const canvas = createCanvas(), context = canvas.getContext('2d')
  const texture = new CanvasTexture(canvas)
  texture.colorSpace = SRGBColorSpace
  texture.anisotropy = 8
  const now = moment()
  let content, areas = [], isFinished = false, wanted

  /** shown is the number of visible entries, focus the entry that stands out. */
  function set({ card: next, shown, focus }, time) {
    const key = JSON.stringify([next, shown, focus])
    if (key === wanted) return
    wanted = key
    content = next
    areas = entries(context, next)
    const values = next.chart?.values.map(entry => entry.value) ?? (next.number ? [next.number.value] : [])
    now.set({ values, count: areas.length, shown, focus }, time)
    isFinished = false
  }

  function draw(time) {
    if (isFinished) return
    isFinished = !now.moves(time)
    paint(context, content, now.at(time))
    texture.needsUpdate = true
  }
  return { texture, set, draw, area: entry => areas[entry - 1], dispose: () => texture.dispose() }
}
