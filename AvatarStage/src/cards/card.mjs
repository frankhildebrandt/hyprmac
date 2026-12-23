/** One card on its own canvas. It is painted again only while something on it moves. */
import { CanvasTexture, SRGBColorSpace } from 'three'
import { entries, face, isAlive, values } from './face.mjs'
import { moment } from './moment.mjs'
import { height, width } from './style.mjs'

const afterglow = 5
/** Pictures per second of a card that never comes to rest. */
const breathing = 12
const browserCanvas = () => Object.assign(document.createElement('canvas'), { width, height })

export function card(createCanvas = browserCanvas, paint = face) {
  const canvas = createCanvas(), context = canvas.getContext('2d')
  const texture = new CanvasTexture(canvas)
  texture.colorSpace = SRGBColorSpace
  texture.anisotropy = 8
  const now = moment()
  let content, areas = [], isFinished = false, wanted, timer, tick

  /** shown is the number of visible entries, focus the entry that stands out. ends is the time at which a timer is over, image the loaded picture of the card. */
  function set({ card: plain, image, shown, focus, ends }, time) {
    const next = { ...plain, image }
    timer = ends
    const key = JSON.stringify([plain, shown, focus])
    if (key === wanted) return
    wanted = key
    content = next
    areas = entries(context, next)
    now.set({ values: values(next), count: areas.length, shown, focus, caption: next.text }, time)
    isFinished = false
  }

  /** The timer moves in small steps until it has finished to glow, a living card moves on and on. */
  function ticks(time) {
    const step = timer !== undefined ? Math.floor(Math.min(time, timer + afterglow) * 30)
      : content && isAlive(content) ? Math.floor(time * breathing) : undefined
    if (step === tick) return false
    tick = step
    return true
  }

  function draw(time) {
    if (!ticks(time) && isFinished) return
    isFinished = !now.moves(time)
    paint(context, content, { ...now.at(time), remaining: timer === undefined ? undefined : timer - time })
    texture.needsUpdate = true
  }
  return { texture, set, draw, area: entry => areas[entry - 1], dispose: () => texture.dispose() }
}
