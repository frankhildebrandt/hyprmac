/**
 * Arrange linked boxes in ranks, so that the links lead forward and cross as little as possible.
 * at is the place within a rank, measured in boxes. A link passes the ranks between its ends in a narrow gap.
 */
const passing = .35, sweeps = 6
const mean = list => list.reduce((sum, value) => sum + value, 0) / list.length

/** The ends of all links from the lower to the higher rank. Links that would close a circle are turned around. */
function forward(count, links) {
  const visits = Array(count).fill('new'), turned = new Set()
  const visit = i => {
    visits[i] = 'open'
    for (const link of links) {
      if (link.from !== i) continue
      if (visits[link.to] === 'open') turned.add(link)
      else if (visits[link.to] === 'new') visit(link.to)
    }
    visits[i] = 'done'
  }
  for (let i = 0; i < count; i++) if (visits[i] === 'new') visit(i)
  return links.map(link => turned.has(link) ? [link.to, link.from] : [link.from, link.to])
}

function rank(count, pairs) {
  const ranks = Array(count).fill(0)
  for (let i = 0; i < count; i++) for (const [from, to] of pairs) ranks[to] = Math.max(ranks[to], ranks[from] + 1)
  for (let i = 0; i < count; i++) {
    const next = pairs.filter(([from]) => from === i).map(([, to]) => ranks[to])
    if (next.length && !pairs.some(([, to]) => to === i)) ranks[i] = Math.min(...next) - 1
  }
  return ranks
}

/** Boxes and the places where links pass a rank are cells. Every way is the list of its cells. */
function cellsOf(ranks, pairs) {
  const cells = ranks.map(rank => ({ rank, size: 1, near: [] }))
  const ways = pairs.map(([from, to]) => {
    const way = [cells[from]]
    for (let rank = ranks[from] + 1; rank < ranks[to]; rank++) way.push({ rank, size: passing, near: [] })
    way.push(cells[to])
    cells.push(...way.slice(1, -1))
    way.slice(1).forEach((cell, i) => {
      cell.near.push(way[i])
      way[i].near.push(cell)
    })
    return way
  })
  return { cells, ways }
}

/** How often the links between neighbouring ranks cross in the current order. */
function crossings(cells) {
  const steps = cells.flatMap(cell => cell.near.filter(next => next.rank > cell.rank).map(next => [cell, next]))
  let count = 0
  steps.forEach(([a, b], i) => steps.slice(i + 1).forEach(([c, d]) => {
    if (a.rank === c.rank && (a.order - c.order) * (b.order - d.order) < 0) count++
  }))
  return count
}

/** Sort every rank by the middle of its neighbours, forward and backward, and keep the best order. */
function untangle(layers, cells) {
  const number = layer => layer.forEach((cell, i) => { cell.order = i })
  layers.forEach(number)
  let best = crossings(cells), kept = cells.map(cell => cell.order)
  for (let sweep = 0; best && sweep < sweeps; sweep++) {
    const way = sweep % 2 ? -1 : 1
    for (const layer of way > 0 ? layers : layers.toReversed()) {
      const wish = new Map(layer.map(cell => {
        const before = cell.near.filter(next => next.rank === cell.rank - way)
        return [cell, before.length ? mean(before.map(next => next.order)) : cell.order]
      }))
      number(layer.sort((a, b) => wish.get(a) - wish.get(b)))
    }
    const now = crossings(cells)
    if (now < best) [best, kept] = [now, cells.map(cell => cell.order)]
  }
  cells.forEach((cell, i) => { cell.order = kept[i] })
  for (const layer of layers) layer.sort((a, b) => a.order - b.order)
}

/** Move every cell as close to its neighbours as the distance to the next ones allows. Cells that touch move as one group. */
function settle(layer) {
  const groups = []
  let start = 0
  for (const [i, cell] of layer.entries()) {
    if (i) start += (layer[i - 1].size + cell.size) / 2
    const wish = cell.near.length ? mean(cell.near.map(next => next.at)) : cell.at
    let group = { wishes: [wish - start], cells: [[cell, start]] }
    while (groups.length && mean(groups.at(-1).wishes) > mean(group.wishes)) {
      const last = groups.pop()
      group = { wishes: [...last.wishes, ...group.wishes], cells: [...last.cells, ...group.cells] }
    }
    groups.push(group)
  }
  for (const { wishes, cells } of groups) for (const [cell, offset] of cells) cell.at = mean(wishes) + offset
}

function spread(layers, cells) {
  for (const layer of layers) {
    let end = -layer.reduce((sum, cell) => sum + cell.size, 0) / 2
    for (const cell of layer) {
      cell.at = end + cell.size / 2
      end += cell.size
    }
  }
  for (let sweep = 0; sweep < sweeps; sweep++) for (const layer of sweep % 2 ? layers.toReversed() : layers) settle(layer)
  const start = Math.min(...cells.map(cell => cell.at - cell.size / 2))
  for (const cell of cells) cell.at = Math.round((cell.at - start) * 1e6) / 1e6
}

/** The places of count boxes, and for every link the places from its source to its target. */
export function arrange(count, links) {
  const pairs = forward(count, links), ranks = rank(count, pairs), { cells, ways } = cellsOf(ranks, pairs)
  const layers = Array.from({ length: Math.max(...ranks) + 1 }, (_, rank) => cells.filter(cell => cell.rank === rank))
  untangle(layers, cells)
  spread(layers, cells)
  const place = ({ rank, at }) => ({ rank, at })
  return {
    ranks: layers.length, breadth: Math.max(...cells.map(cell => cell.at + cell.size / 2)),
    places: cells.slice(0, count).map(place),
    ways: ways.map((way, i) => (pairs[i][0] === links[i].from ? way : way.toReversed()).map(place)),
  }
}
