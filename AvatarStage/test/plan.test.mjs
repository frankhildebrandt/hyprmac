import assert from 'node:assert/strict'
import { test } from 'node:test'
import { plan } from '../src/cards/plan.mjs'
import { heightOf } from '../src/cards/text.mjs'
import { surface } from './surface.mjs'

const box = { x: 130, y: 200, width: 1660, height: 780 }
const steps = ['Antrag eingegangen', 'Daten prüfen', 'Unterlagen vollständig?', 'Fehlendes anfordern', 'Betrag berechnen', 'Freigabe einholen',
  'Bescheid schreiben', 'Bescheid versenden', 'Zahlung anweisen', 'Akte schließen', 'Statistik melden', 'Archivieren']
const nodes = count => steps.slice(0, count).map((text, i) => ({ id: 'n' + i, text }))
const linked = (...pairs) => pairs.map(([from, to, text]) => ({ from: 'n' + from, to: 'n' + to, text }))
const chain = count => linked(...Array.from({ length: count - 1 }, (_, i) => [i, i + 1]))
const planned = (flow, room = box) => plan(surface().context, flow, room)

/** Every point of a link lies in one of these boxes only if the link begins or ends there. */
function passes(drawn) {
  return drawn.links.some(link => Array.from({ length: 60 }, (_, k) => link.way.at(k / 59 * link.way.length).point).some(([x, y]) =>
    drawn.boxes.some((area, i) => i !== link.from && i !== link.to && x > area.x + 4 && x < area.x + area.width - 4 && y > area.y + 4 && y < area.y + area.height - 4)))
}

test('a long chain with ways back stays readable and its links pass no box', () => {
  for (let count = 6; count <= 12; count++) {
    for (const back of [[[3, 1]], [[3, 1, 'nein, es fehlt etwas']], [[count - 1, 0]], [[4, 2, 'zurück'], [count - 1, 1]], [[0, 5]]]) {
      const drawn = planned({ nodes: nodes(count), links: [...chain(count), ...linked(...back)] }), [first] = drawn.boxes
      assert.ok(first.text.size >= 26, `${count} ${back} ${first.text.size}`)
      assert.ok(!passes(drawn), `${count} ${back}`)
    }
  }
})

test('the links of a folded chain stay straight beside a way back', () => {
  const { links } = planned({ nodes: nodes(8), links: [...chain(8), ...linked([3, 1])] })
  const heights = links[0].way.until(links[0].way.length).map(([, y]) => y)
  assert.ok(Math.max(...heights) - Math.min(...heights) < 1, heights.join())
})

test('boxes keep a positive size and hold their texts, however many ranks there are', () => {
  for (const room of [box, { ...box, width: 850 }, { ...box, height: 420 }]) {
    for (let count = 2; count <= 12; count++) {
      const side = [...chain(count - 1), ...linked([0, count - 1])]
      for (const note of [undefined, 'Version 12']) {
        const drawn = planned({ nodes: nodes(count).map(node => ({ ...node, note })), links: side }, room)
        for (const { width, height, text, note } of drawn.boxes) {
          assert.ok(width > 30 && height > 20, `${count} ${width} ${height}`)
          assert.ok(heightOf(text) + (note ? heightOf(note) : 0) <= height + 1, `${count} ${heightOf(text)} in ${height}`)
        }
      }
    }
  }
})

test('a new note leaves every box where it is', () => {
  const texts = ['Browser', 'API Gateway', 'Auth Service', 'PostgreSQL Datenbank', 'Cache', 'Worker', 'Nachrichten Queue']
  for (let count = 2; count <= 7; count++) {
    for (const tree of [i => i - 1, i => i >> 1, () => 0]) {
      const flow = { nodes: texts.slice(0, count).map((text, i) => ({ id: 'n' + i, text })), links: linked(...Array.from({ length: count - 1 }, (_, i) => [tree(i + 1), i + 1])) }
      const places = ({ boxes }) => boxes.map(({ x, y, width, height }) => [x, y, width, height])
      assert.deepEqual(places(planned({ ...flow, nodes: flow.nodes.map((node, i) => i ? node : { ...node, note: '3 min' }) })), places(planned(flow)))
    }
  }
})

test('the words of a link and of its way back stand on different sides', () => {
  const flow = { nodes: nodes(3), links: linked([0, 1, 'Anfrage'], [1, 0, 'Antwort'], [1, 2, 'SQL']) }
  for (const room of [box, { ...box, width: 700 }]) assert.deepEqual(planned(flow, room).links.map(({ place }) => place ? 1 : 0), [1, 1, 0])
  const [there, back] = planned(flow).links, [upper, lower] = [there, back].map(({ way }) => way.at(way.length / 2).point[1]).sort((a, b) => a - b), middle = (upper + lower) / 2
  const sides = [there, back].map(({ place }) => Math.sign(place.y + place.height / 2 - middle))
  assert.deepEqual(sides.toSorted(), [-1, 1])
})

test('a long word gets a wide box instead of small texts everywhere', () => {
  const texts = ['Webshop', 'Bestell-API', 'Bezahlt?', 'Lager', 'Zahlungserinnerung']
  const flow = { nodes: texts.map((text, i) => ({ id: 'n' + i, text, note: 'per E-Mail' })), links: linked([0, 1, 'HTTPS'], [1, 2], [2, 3, 'ja'], [2, 4, 'nein']) }
  const { boxes } = planned(flow), short = planned({ ...flow, nodes: flow.nodes.map(node => ({ ...node, text: node.text.slice(0, 7) })) }).boxes
  assert.ok(boxes[4].width > boxes[0].width * 1.4, `${boxes[4].width} ${boxes[0].width}`)
  assert.ok(boxes[4].text.size > short[4].text.size * .65, `${boxes[4].text.size} ${short[4].text.size}`)
  assert.ok(boxes[3].width === boxes[4].width)
  for (const { width, height } of boxes) assert.ok(width > height * 1.2, `${width} ${height}`)
})
