/** One card on its own canvas. It is painted again only while something on it moves. */
import { liveTexture } from '../live.mjs'
import { entries, face, origins, pace, values } from './face.mjs'
import { moment } from './moment.mjs'
import { dressed, height, width } from './style.mjs'

const afterglow = 5
const browserCanvas = () => Object.assign(document.createElement('canvas'), { width, height })

export function card(createCanvas = browserCanvas, paint = face) {
  const canvas = createCanvas(), context = canvas.getContext('2d')
  const texture = liveTexture(canvas, { isOpaque: true })
  texture.anisotropy = 8
  const now = moment()
  let content, outfit, areas = [], blocks = [], isFinished = false, wanted, timer, tick

  /** shown is the number of visible entries, focus the entry that stands out. ends is the time at which a timer is over, image and images the loaded pictures of the card, outfit its loaded design. */
  function set({ card: plain, outfit: worn, image, images, shown, focus, ends }, time) {
    const next = { ...plain, image, images }
    timer = ends
    const key = JSON.stringify([plain, shown, focus])
    if (key === wanted && outfit === worn) return
    wanted = key
    content = next
    outfit = worn
    areas = dressed(outfit, () => entries(context, next))
    now.set({ values: values(next), origins: origins(next), count: areas.length, shown, focus, caption: next.text }, time)
    isFinished = false
  }

  /** The timer moves in small steps until it has finished to glow, a living card moves on and on. */
  function ticks(time) {
    const living = content && pace(content)
    const step = timer !== undefined ? Math.floor(Math.min(time, timer + afterglow) * 30)
      : living ? Math.floor(time * living) : undefined
    if (step === tick) return false
    tick = step
    return true
  }

  function draw(time) {
    if (!ticks(time) && isFinished) return
    isFinished = !now.moves(time)
    const state = { ...now.at(time), remaining: timer === undefined ? undefined : timer - time }
    blocks = dressed(outfit, () => paint(context, content, state))
    texture.needsUpdate = true
  }
  return { texture, set, draw, area: entry => areas[entry - 1], dispose: () => texture.dispose(), get blocks() { return blocks }, get outfit() { return outfit } }
}
