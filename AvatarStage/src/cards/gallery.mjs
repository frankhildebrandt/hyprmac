/** Several pictures side by side, each of them whole and with a label below. */
import { apart, font, ink } from './style.mjs'
import { fit, heightOf, rise } from './text.mjs'

const gap = 50, corner = 20, labelRoom = 76
const shapeOf = image => image ? image.width / image.height : 16 / 9

/** The places of whole pictures in rows. All pictures of a row are equally high, and every row stands in the middle. */
function arranged(shapes, columns, box, footer) {
  const rows = Math.ceil(shapes.length / columns), room = (box.height - gap * (rows - 1)) / rows - footer
  return Array.from({ length: rows }, (_, row) => {
    const own = shapes.slice(row * columns, (row + 1) * columns), gaps = gap * (own.length - 1), sum = own.reduce((a, b) => a + b, 0)
    const height = Math.min(room, (box.width - gaps) / sum), y = box.y + row * (room + footer + gap) + (room - height) / 2
    let x = box.x + (box.width - gaps - sum * height) / 2
    return own.map(shape => {
      const place = { x, y, width: shape * height, height }
      x += place.width + gap
      return place
    })
  }).flat()
}

/** The number of columns that shows the pictures as large as possible. */
function places({ pictures, images = [] }, box) {
  const shapes = pictures.map((_, i) => shapeOf(images[i])), footer = pictures.some(({ label }) => label) ? labelRoom : 0
  const size = list => list.reduce((sum, { width, height }) => sum + width * height, 0)
  return shapes.map((_, i) => arranged(shapes, i + 1, box, footer)).reduce((best, next) => size(next) > size(best) ? next : best)
}

export const areas = (context, card, box) => places(card, box)

function frame(context, { x, y, width, height }) {
  context.beginPath()
  context.roundRect(x, y, width, height, corner)
}

export function paint(context, card, box, now) {
  places(card, box).forEach((place, i) => {
    const arrival = now.arrival(i), image = card.images?.[i], { x, y, width, height } = place
    if (!arrival || !image) return
    apart(context, () => {
      context.globalAlpha = arrival * now.light(i)
      context.translate(0, (1 - arrival) * 60)
      apart(context, () => {
        frame(context, place)
        context.clip()
        context.drawImage(image, x, y, width, height)
      })
      Object.assign(context, { strokeStyle: card.accent + '70', lineWidth: 3 })
      frame(context, place)
      context.stroke()
      const { label } = card.pictures[i]
      if (!label) return
      const name = fit(context, label, { width, size: 44, least: 26, weight: 600 })
      rise(context, name, { x: x + width / 2, y: y + height + (labelRoom - heightOf(name)) / 2 + 6, colour: ink, progress: arrival, align: 'center' })
    })
  })
  context.font = font(40)
}
