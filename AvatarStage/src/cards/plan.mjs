/** Places, sizes and texts of a flow in its box. It takes the direction that allows the largest text. */
import { arrange } from './graph.mjs'
import { route } from './route.mjs'
import { fit } from './text.mjs'

const words = { size: 52, least: 17, weight: 600 }, signs = { size: 32, least: 20, weight: 500 }
const largest = { width: 470, height: 200 }, tip = 10
/** How much of its width a shape has for its text. */
const roomIn = { box: .9, round: .84, store: .88, decision: .72 }

/** The text of a box and the note below it. All boxes of a flow share their sizes. */
function wording(context, nodes, { width, height }) {
  const hasNote = nodes.some(node => node.note)
  const limits = node => ({ ...words, size: Math.min(words.size, height * (hasNote ? .4 : .5)), width: width * roomIn[node.shape ?? 'box'], lines: height > (hasNote ? 150 : 90) ? 2 : 1 })
  const fitted = nodes.map(node => fit(context, node.text, limits(node))), size = Math.min(...fitted.map(text => text.size))
  return {
    score: fitted.some(text => text.isCut) ? 0 : size,
    texts: nodes.map(node => fit(context, node.text, { ...limits(node), size })),
    notes: nodes.map(node => node.note && fit(context, node.note, { ...limits(node), size: size * .72, least: 15, lines: 1, weight: 500 })),
  }
}

/** The room between two ranks. A link to the right needs its text to fit in there. */
function gapOf(context, links, along) {
  const widest = Math.max(0, ...links.filter(link => link.text).map(link => {
    fit(context, link.text, { ...signs, width: Infinity })
    return context.measureText(link.text).width
  }))
  if (along) return widest ? 88 : 66
  return Math.min(Math.max(90, widest && widest + 56), 300)
}

/** The largest boxes for a number of them behind each other, and as many boxes side by side as breadth says. */
function measure(box, along, { ranks, breadth, gap }) {
  const [long, wide] = along ? ['height', 'width'] : ['width', 'height'], beside = along ? 44 : 34
  const pitch = Math.min(box[wide] / breadth, largest[wide] * 1.5)
  const size = { [long]: Math.min(largest[long], (box[long] - gap * (ranks - 1)) / ranks), [wide]: Math.min(largest[wide], pitch - beside) }
  const step = ranks > 1 ? Math.min(size[long] + gap * 1.7, (box[long] - size[long]) / (ranks - 1)) : 0
  const first = [box.x, box.y][along] + (box[long] - step * (ranks - 1)) / 2, edge = [box.x, box.y][1 - along] + (box[wide] - pitch * breadth) / 2
  return { size, step, pitch, first, edge, half: size[long] / 2, gap: step - size[long] }
}

/** along is 0 for a flow to the right and 1 for a flow down. */
function straight(context, { nodes, links }, graph, box, along) {
  const { first, edge, step, pitch, ...sizes } = measure(box, along, { ...graph, gap: gapOf(context, links, along) })
  const place = ({ rank, at }) => along ? [edge + at * pitch, first + rank * step] : [first + rank * step, edge + at * pitch]
  return { ...sizes, along, place, ...wording(context, nodes, sizes.size) }
}

/** A chain in lines that run to the right and back again. A link between two lines leads down. */
function folded(context, { nodes, links }, graph, box, across) {
  const down = Math.ceil(graph.ranks / across), gap = gapOf(context, links, 0)
  const { size, step, pitch, first, edge, ...sizes } = measure(box, 0, { ranks: across, breadth: down, gap })
  const place = ({ rank }) => {
    const line = Math.floor(rank / across), along = rank % across
    return [first + (line % 2 ? across - 1 - along : along) * step, edge + (line + .5) * pitch]
  }
  return { ...sizes, size, along: 0, place, ...wording(context, nodes, size) }
}

function drafts(context, flow, graph, box) {
  const both = [0, 1].map(along => straight(context, flow, graph, box, along))
  const lines = graph.breadth === 1 ? [2, 3, 4].filter(down => graph.ranks >= down * 2) : []
  return [...both, ...lines.map(down => folded(context, flow, graph, box, Math.ceil(graph.ranks / down)))]
}

/** Several links at one side of a box begin side by side, in the order of their other ends. */
function ports(links, ways, { size, along }) {
  const sides = new Map(), room = size[along ? 'width' : 'height'] * .5
  ways.forEach((way, i) => [[links[i].from, way[0], way[1]], [links[i].to, way.at(-1), way.at(-2)]].forEach(([node, own, next], end) => {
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
  const shift = ports(links, graph.ways, drawn), { place, size } = drawn
  return graph.ways.map((way, i) => {
    const stops = way.map(place), last = way.length - 1
    /** In a folded chain a link between two lines leads down. */
    const along = Math.abs(stops[0][0] - stops[1][0]) < 1e-6 ? 1 : drawn.along, half = [size.width, size.height][along] / 2
    const forward = Math.sign(stops[1][along] - stops[0][along])
    const beside = (k, main, cross) => {
      const point = [...stops[k]]
      point[along] += main * forward
      point[1 - along] += cross
      return point
    }
    return route(way.flatMap((_, k) => [
      ...k ? [beside(k, k === last ? -half - tip : -half, k === last ? shift(i, 1) : 0)] : [],
      ...k < last ? [beside(k, half, k ? 0 : shift(i, 0))] : [],
    ]), along)
  })
}

export function plan(context, flow, box) {
  const { nodes, links } = flow, index = new Map(nodes.map((node, i) => [node.id, i]))
  const ends = links.map(({ from, to }) => ({ from: index.get(from), to: index.get(to) })), graph = arrange(nodes.length, ends)
  const drawn = drafts(context, flow, graph, box).reduce((best, next) => next.score > best.score * 1.05 ? next : best)
  const { size: { width, height }, texts, notes, along, gap } = drawn
  return {
    boxes: graph.places.map((cell, i) => {
      const [x, y] = drawn.place(cell)
      return { x: x - width / 2, y: y - height / 2, width, height, text: texts[i], note: notes[i] }
    }),
    links: routes(ends, graph, drawn).map((way, i) => ({
      ...ends[i], way, isBeside: !along, text: links[i].text && fit(context, links[i].text, { ...signs, width: along ? 300 : gap - 30 }),
    })),
  }
}
