/** Places for the words of a link that leads beside its way back. They stand on the outer side of their own line and keep clear of everything else. */
import { heightOf, widthOf } from './text.mjs'

/** The middle of a link comes first. Its ends are only better if they have more room. */
const shares = [.5, .42, .58, .34, .66, .26, .74], apart = 10

const sampled = way => Array.from({ length: 49 }, (_, i) => way.at(way.length * i / 48).point)
const between = (area, [x, y]) => Math.hypot(Math.max(area.x - x, 0, x - area.x - area.width), Math.max(area.y - y, 0, y - area.y - area.height))

/** The distance between two areas. It is negative if they overlap. */
const gapOf = (a, b) => Math.max(a.x - b.x - b.width, b.x - a.x - a.width, a.y - b.y - b.height, b.y - a.y - a.height)

/** Words of that size next to a part of the way, on the side away from the way back. */
function beside({ way, back }, share, { width, height }) {
  const { point: [x, y], angle } = way.at(way.length * share), [otherX, otherY] = back.at(back.length * (1 - share)).point
  const across = [-Math.sin(angle), Math.cos(angle)], away = Math.sign(across[0] * (x - otherX) + across[1] * (y - otherY)) || 1
  const [right, down] = across.map(part => part * away), distance = Math.abs(right) * width / 2 + Math.abs(down) * height / 2 + apart
  return { x: x + right * distance - width / 2, y: y + down * distance - height / 2, width, height, align: Math.abs(right) < .7 ? 'center' : right < 0 ? 'right' : 'left' }
}

/** The best place for the words of every link that has a way back. variants are its words in several forms, the usual one first. */
export function signposts(context, links, boxes, card) {
  const lines = links.flatMap(({ way }) => sampled(way)), taken = [...boxes]
  return links.map(link => {
    if (!link.variants || !link.back) return { text: link.variants?.[0] }
    const places = link.variants.flatMap((text, k) => shares.map((share, i) => {
      const area = beside(link, share, { width: widthOf(context, text), height: heightOf(text) })
      const room = Math.min(apart, area.x - card.x, card.x + card.width - area.x - area.width, ...taken.map(other => gapOf(area, other)), ...lines.map(point => between(area, point)))
      return { text, place: area, score: room - i * .5 - k * 2 }
    }))
    const { text, place } = places.reduce((best, next) => next.score > best.score ? next : best)
    taken.push(place)
    return { text, place }
  })
}
