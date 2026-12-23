/** Places, sizes and texts of a flow in its box. It takes the direction that allows the largest text. */
import { detours } from './detour.mjs'
import { arrange } from './graph.mjs'
import { route } from './route.mjs'
import { shares, widthOf } from './shares.mjs'
import { fit, leading } from './text.mjs'

const words = { size: 52, least: 17, weight: 600 }, signs = { size: 32, least: 20, weight: 500 }
const largest = { width: 470, height: 200 }, least = { width: 120, height: 44 }, tip = 10
/** A note is that much smaller than its text. */
const small = .72
/** How much of its width a shape has for its text. */
const roomIn = { box: .9, round: .84, store: .88, decision: .72 }

/** The largest text of a box in one line or in two, with room for a note below it. */
function wordsIn(context, { text, shape = 'box' }, { width, height }, hasNote, size = words.size) {
  const [one, two] = [1, 2].map(lines => fit(context, text, {
    ...words, lines, width: width * roomIn[shape], size: Math.min(size, height * .5, height * .82 / (leading * (lines + (hasNote ? small : 0)))),
  }))
  return !two.isCut && (one.isCut || two.size > one.size) ? two : one
}

/** All boxes of a flow share the size of their texts. */
function wording(context, nodes, areas) {
  const hasNote = nodes.some(node => node.note), size = Math.min(...nodes.map((node, i) => wordsIn(context, node, areas[i], hasNote).size))
  return {
    texts: nodes.map((node, i) => wordsIn(context, node, areas[i], hasNote, size)),
    notes: nodes.map(({ note, shape = 'box' }, i) => note && fit(context, note, { width: areas[i].width * roomIn[shape], size: size * small, least: Math.min(15, size * small), weight: 500 })),
  }
}

/** How well the boxes can be read. Notes come and go, so every draft is judged as if it had some. */
function judge(context, nodes, areas) {
  const fitted = nodes.map((node, i) => wordsIn(context, node, areas[i], true))
  return Math.min(...fitted.map(text => text.size)) * (fitted.some(text => text.isCut) ? .3 : 1)
}

/** The link that leads back beside this one. */
const wayBack = (link, links) => links.find(other => other.from === link.to && other.to === link.from)

/** The room between two ranks. A link to the right needs its text to fit in there. */
function gapOf(context, links, along) {
  const widest = Math.max(0, ...links.filter(link => link.text).map(link => {
    fit(context, link.text, { ...signs, width: Infinity })
    return context.measureText(link.text).width
  }))
  if (along) return widest ? 88 : 66
  return Math.min(Math.max(links.some(link => link.text && wayBack(link, links)) ? 200 : 90, widest && widest + 56), 300)
}

/** The largest boxes for a number of them behind each other, and as many boxes side by side as breadth says. Many boxes stand closer together. */
function measure(box, along, { ranks, breadth, gap, beside = along ? 44 : 34 }) {
  const [long, wide] = along ? ['height', 'width'] : ['width', 'height'], room = Math.max(24, (box[long] - least[long] * ranks) / (ranks - 1 || 1))
  const pitch = Math.min(box[wide] / breadth, largest[wide] * 1.5), narrow = Math.min(gap, room)
  const size = { [long]: Math.min(largest[long], (box[long] - narrow * (ranks - 1)) / ranks), [wide]: Math.min(largest[wide], Math.max(pitch - beside, pitch * .55)) }
  const step = ranks > 1 ? Math.min(size[long] + narrow * 1.7, (box[long] - size[long]) / (ranks - 1)) : 0
  const first = [box.x, box.y][along] + (box[long] - step * (ranks - 1)) / 2, edge = [box.x, box.y][1 - along] + (box[wide] - pitch * breadth) / 2
  return { size, step, pitch, first, edge, gap: step - size[long] }
}

function down(context, { links }, graph, box) {
  const { first, edge, step, pitch, size, gap } = measure(box, 1, { ...graph, gap: gapOf(context, links, 1) })
  return { gap, along: 1, sizeOf: () => size, place: ({ rank, at }) => [edge + at * pitch, first + rank * step] }
}

/** Every rank is as wide as its texts need in that many lines. The narrowest box is still wider than high. */
function right(context, { nodes, links }, graph, box, lines) {
  const { edge, pitch, size: { width, height: highest }, gap } = measure(box, 0, { ...graph, gap: gapOf(context, links, 0) })
  const needs = Array(graph.ranks).fill(0)
  nodes.forEach(({ text, shape = 'box' }, i) => {
    const { rank } = graph.places[i]
    needs[rank] = Math.max(needs[rank], widthOf(context, text, lines, words.weight) / roomIn[shape])
  })
  const widths = shares(needs, box.width - gap * (graph.ranks - 1), { least: Math.min(least.width, width), most: largest.width, size: words.size })
  const height = Math.min(highest, Math.max(Math.min(...widths) * .8, least.height))
  const before = rank => widths.slice(0, rank).reduce((sum, next) => sum + next + gap, 0)
  const start = box.x + (box.width - before(graph.ranks) + gap) / 2
  return { gap, along: 0, sizeOf: ({ rank }) => ({ width: widths[rank], height }), place: ({ rank, at }) => [start + before(rank) + widths[rank] / 2, edge + at * pitch] }
}

/** A chain in lines that run to the right and back again. A link between two lines leads down, one that leaves the chain runs between the lines. */
function folded(context, { links }, graph, box, across) {
  const down = Math.ceil(graph.ranks / across), leaving = links.filter((_, i) => graph.ways[i].length > 2)
  const gap = gapOf(context, links.filter(link => !leaving.includes(link)), 0)
  /** Links that lead down to the next line. Their words need a gap in which they fit. */
  const turning = links.filter((_, i) => graph.ways[i].length === 2 && new Set(graph.ways[i].map(({ rank }) => Math.floor(rank / across))).size > 1)
  const beside = 34 + (leaving.length ? 26 + leaving.reduce((sum, { text }) => sum + (text ? 44 : 22), 0) : 0) + (turning.some(({ text }) => text) ? 40 : 0)
  const drawn = measure(box, 0, { ranks: across, breadth: down, gap, beside }), { size, step, pitch, first, edge, gap: distance } = drawn
  const cell = rank => {
    const line = Math.floor(rank / across), along = rank % across
    return { line, x: first + (line % 2 ? across - 1 - along : along) * step, y: edge + (line + .5) * pitch }
  }
  const place = ({ rank }) => [cell(rank).x, cell(rank).y]
  return { gap: distance, along: 0, sizeOf: () => size, place, detours: detours(leaving.map(link => graph.ways[links.indexOf(link)]), cell, drawn, { across, down, tip }) }
}

function drafts(context, flow, graph, box) {
  const lines = graph.ranks === flow.nodes.length ? [2, 3, 4].filter(count => graph.ranks >= count * 2) : []
  return [right(context, flow, graph, box, 1), right(context, flow, graph, box, 2), down(context, flow, graph, box), ...lines.map(count => folded(context, flow, graph, box, Math.ceil(graph.ranks / count)))]
    .map(draft => ({ ...draft, score: judge(context, flow.nodes, graph.places.map(draft.sizeOf)) }))
}

/** Several links at one side of a box begin side by side, in the order of their other ends. */
function ports(links, ways, { sizeOf, along, detours }) {
  const sides = new Map(), room = sizeOf(ways[0]?.[0] ?? { rank: 0 })[along ? 'width' : 'height'] * .5
  ways.forEach((way, i) => detours?.has(way) || [[links[i].from, way[0], way[1]], [links[i].to, way.at(-1), way.at(-2)]].forEach(([node, own, next], end) => {
    const side = `${node} ${Math.sign(next.rank - own.rank)}`
    sides.set(side, [...sides.get(side) ?? [], { key: `${i} ${end}`, at: next.at }])
  }))
  const shifts = new Map()
  for (const side of sides.values()) {
    const distance = Math.min(46, room / side.length)
    side.sort((a, b) => a.at - b.at).forEach(({ key }, k) => shifts.set(key, (k - (side.length - 1) / 2) * distance))
  }
  return (i, end) => shifts.get(`${i} ${end}`)
}

/** From box to box. A link that passes a rank runs straight between its boxes. */
function routes(links, graph, drawn) {
  const shift = ports(links, graph.ways, drawn), { place, sizeOf } = drawn
  return graph.ways.map((way, i) => {
    if (drawn.detours?.has(way)) return drawn.detours.get(way)
    const stops = way.map(place), last = way.length - 1
    /** In a folded chain a link between two lines leads down. */
    const along = Math.abs(stops[0][0] - stops[1][0]) < 1e-6 ? 1 : drawn.along, half = k => sizeOf(way[k])[along ? 'height' : 'width'] / 2
    const forward = Math.sign(stops[1][along] - stops[0][along])
    const beside = (k, main, cross) => {
      const point = [...stops[k]]
      point[along] += main * forward
      point[1 - along] += cross
      return point
    }
    return route(way.flatMap((_, k) => [
      ...k ? [beside(k, k === last ? -half(k) - tip : -half(k), k === last ? shift(i, 1) : 0)] : [],
      ...k < last ? [beside(k, half(k), k ? 0 : shift(i, 0))] : [],
    ]), along)
  })
}

/** The words of an upright link may reach that far into the margin of the card. They stand at this distance from the link and from a box. */
const beyond = 60, apart = 14
/** The boxes in the lines above and below the middle of a word count, too. */
const reach = signs.size * .6

/** The width up to the next box, or to the edge of the card, for words that stand beside their link. */
function roomBeside({ way, side }, boxes, card) {
  const { point: [x, y], angle } = way.at(way.length / 2)
  if (!side || Math.abs(Math.sin(angle)) <= .7) return Infinity
  const edges = boxes.filter(box => y > box.y - reach && y < box.y + box.height + reach).map(box => side > 0 ? box.x - apart : box.x + box.width + apart)
  const ends = [...edges, side > 0 ? card.x + card.width + beyond : card.x - beyond].map(edge => (edge - x) * side).filter(room => room > 0)
  return Math.min(...ends) - apart
}

/** Which side of its line the words of a link take, if a link leads back beside it. */
function sideOf(link, links) {
  const back = link.text && wayBack(link, links)
  if (!back) return undefined
  const { point: [x, y], angle } = link.way.at(link.way.length / 2), [otherX, otherY] = back.way.at(back.way.length / 2).point
  return Math.sign(Math.abs(Math.sin(angle)) < .7 ? y - otherY : x - otherX) || (link.from < link.to ? -1 : 1)
}

export function plan(context, flow, box) {
  const { nodes, links } = flow, index = new Map(nodes.map((node, i) => [node.id, i]))
  const ends = links.map(({ from, to }) => ({ from: index.get(from), to: index.get(to) })), graph = arrange(nodes.length, ends)
  const drawn = drafts(context, flow, graph, box).reduce((best, next) => next.score > best.score * 1.05 ? next : best)
  const { along, gap } = drawn, sizes = graph.places.map(drawn.sizeOf), { texts, notes } = wording(context, nodes, sizes)
  /** Words in a narrow place beside their link may take several lines. */
  const sign = (text, isFree, room) => text && fit(context, text, { ...signs, lines: room < 200 ? 3 : 1, size: along ? Math.min(signs.size, gap * .8) : signs.size, least: 16, width: Math.min(room, isFree ? 300 : Math.max(40, gap - 30)) })
  const found = routes(ends, graph, drawn).map((way, i) => ({ ...ends[i], way, isBeside: !along, text: links[i].text }))
  const signed = found.map(link => ({ ...link, side: sideOf(link, found) }))
  const boxes = graph.places.map((cell, i) => {
    const [x, y] = drawn.place(cell), { width, height } = sizes[i]
    return { x: x - width / 2, y: y - height / 2, width, height, text: texts[i], note: notes[i] }
  })
  return { boxes, links: signed.map((link, i) => ({ ...link, text: sign(link.text, along || graph.ways[i].length > 2, roomBeside(link, boxes, box)) })) }
}
