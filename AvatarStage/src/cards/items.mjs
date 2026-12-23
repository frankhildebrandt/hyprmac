/** A list with numbers or dots whose entries slide in one after the other. */
import { apart, densest, font, glowing, ink } from './style.mjs'
import { fit, heightOf, rise } from './text.mjs'

const chip = .3

function rows({ items }, box) {
  const height = Math.min(230, box.height / items.length)
  return items.map((text, i) => ({ text, x: box.x, y: box.y + i * height, width: box.width, height }))
}

/** All points have the size of the longest one, as long as the others can still be read well. */
function blocks(context, list) {
  const own = list.map(({ text, width, height }) => block(context, text, width, height))
  const common = Math.min(...own.map(({ size }) => size))
  return own.map(({ size, limits }, i) => fit(context, list[i].text, { ...limits, size: Math.max(common, size * .7) }))
}

export function areas(context, card, box) {
  const list = rows(card, box), words = blocks(context, list)
  return list.map(({ x, y, width, height }, i) => {
    context.font = font(words[i].size, words[i].weight)
    const longest = Math.max(...words[i].lines.map(line => context.measureText(line).width))
    return { x: x - 20, y: y + height * .04, width: Math.min(width + 20, height + longest + 50), height: height * .92 }
  })
}

/** A low row has room for one line, which may be larger in return. A long text takes one line more. */
function block(context, text, width, height) {
  const isHigh = height > 130, room = { width: width - height, weight: 500 }
  const usual = { ...room, lines: isHigh ? 2 : 1, size: Math.min(84, height * (isHigh ? .4 : height > densest ? .47 : .6)), least: height * .27 }
  const longer = { ...room, lines: isHigh ? 3 : 2, size: height * (isHigh ? .27 : .36), least: height * .17 }
  const limits = fit(context, text, usual).isCut ? longer : usual
  return { ...fit(context, text, limits), limits }
}

function sign(context, { accent, bullets }, i, x, y, radius, arrival) {
  glowing(context, accent, 34, faint => {
    context.fillStyle = faint(accent)
    context.beginPath()
    context.arc(x, y, radius * (bullets ? .36 : 1) * (.6 + .4 * arrival), 0, 7)
    context.fill()
  })
  if (bullets) return
  Object.assign(context, { fillStyle: '#04202c', font: font(radius * 1.05, 700), textAlign: 'center', textBaseline: 'middle' })
  context.fillText(String(i + 1), x, y + radius * .05)
}

export function paint(context, card, box, now) {
  const list = rows(card, box), words = blocks(context, list)
  list.forEach(({ x, y, height }, i) => {
    const arrival = now.arrival(i)
    if (!arrival) return
    apart(context, () => {
      context.globalAlpha = arrival * now.light(i)
      context.translate((1 - arrival) * -90, 0)
      const radius = chip * height, middle = y + height / 2
      sign(context, card, i, x + radius, middle, radius, arrival)
      rise(context, words[i], { x: x + height * .8, y: middle - heightOf(words[i]) / 2, colour: ink, progress: 1 })
    })
  })
}
