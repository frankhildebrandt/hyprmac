import assert from 'node:assert/strict'
import { test } from 'node:test'
import { paint, values } from '../src/cards/flow.mjs'
import { moment } from '../src/cards/moment.mjs'
import { plan } from '../src/cards/plan.mjs'
import { surface } from './surface.mjs'

const wide = { x: 130, y: 200, width: 1660, height: 780 }, narrow = { ...wide, width: 620 }
const flowOf = (names, links) => ({ nodes: names.map(text => ({ id: text, text })), links: links.map(([from, to, text]) => ({ from, to, text })) })
const chain = names => names.slice(1).map((name, i) => [names[i], name])

/** Every painted text of a link as a box, with the least distance to its own way and to the way back. */
function words(flow, box) {
  const { context, written } = surface(), now = moment(), drawn = plan(context, flow, box)
  now.set({ values: values({ flow }), count: flow.nodes.length }, 0)
  paint(context, { flow, accent: '#46d6ff' }, box, now.at(30))
  return flow.links.flatMap((link, i) => {
    const back = flow.links.findIndex(other => other.from === link.to && other.to === link.from)
    if (!link.text || back < 0) return []
    const lines = written.filter(({ text }) => drawn.links[i].text.lines.includes(text)), { x, y, size, align } = lines[0], width = Math.max(...lines.map(({ text }) => text.length)) * size / 2
    assert.equal(lines.map(({ text }) => text).join(' '), link.text)
    const area = { left: x - width * { left: 0, center: .5, right: 1 }[align], top: y - size * .75, width, height: lines.at(-1).y - y + size * .75 }
    const distance = ({ way }) => Math.min(...Array.from({ length: 200 }, (_, k) => {
      const [px, py] = way.at(k / 199 * way.length).point
      return Math.hypot(Math.max(area.left - px, 0, px - area.left - area.width), Math.max(area.top - py, 0, py - area.top - area.height))
    }))
    const inside = drawn.boxes.some(({ x, y, width, height }) => area.left < x + width && area.left + area.width > x && area.top < y + height && area.top + area.height > y)
    return [{ text: link.text, own: distance(drawn.links[i]), other: distance(drawn.links[back]), nearest: Math.min(...drawn.links.map(distance)), inside, beyond: Math.max(box.x - area.left, area.left + width - box.x - box.width) }]
  })
}

const pair = ['Entwickeln', 'Tests'], long = ['Idee', 'Entwurf', 'Entwickeln', 'Tests', 'Freigabe', 'Bauen', 'Ausliefern', 'Messen']
for (const [name, names, box] of [['to the right', pair, wide], ['down', [...pair, 'Ausliefern', 'Messen', 'Lernen'], narrow], ['in lines', long, wide]]) {
  test(`the words of a link stand clearly beside its own way in a flow ${name}`, () => {
    for (let i = 0; i + 1 < names.length; i++) for (const there of [undefined, 'fertig']) for (const back of ['nein', 'nein, es fehlt etwas']) {
      const links = chain(names).map((link, k) => k === i ? [...link, there] : link)
      const found = words(flowOf(names, [...links, [names[i + 1], names[i], back]]), box)
      assert.equal(found.length, there ? 2 : 1)
      for (const { text, own, other, inside, beyond } of found) {
        assert.ok(other > own + 15 && !inside, `${text} at ${i} beside ${there}: ${own} ${other} ${inside}`)
        assert.ok(beyond < 70, `${text} at ${i} leaves the card by ${beyond}`)
      }
    }
  })
}

test('the words of a steep link stay between its boxes', () => {
  const names = ['Prüfen', 'Bauen', 'Liefern', 'Melden']
  for (const text of ['nein', 'nein, es fehlt etwas']) {
    const found = words(flowOf(names, [['Prüfen', 'Bauen', text], ['Bauen', 'Liefern'], ['Prüfen', 'Melden'], ['Bauen', 'Prüfen']]), wide)
    for (const { own, other, inside } of found) assert.ok(!inside && other > own, `${text}: ${own} ${other} ${inside}`)
  }
})

test('no line runs through the words of a slanting link and its way back', () => {
  const others = ['Bauen', 'Liefern', 'Melden', 'Lernen']
  for (let count = 2; count <= others.length; count++) for (let at = 0; at < count; at++) for (const [there, back] of [['geht los', 'fehlt etwas'], ['ja', 'nein'], ['nein, es fehlt etwas', 'alles in Ordnung']]) for (const box of [wide, ...count < 3 ? [{ ...wide, height: 460 }] : []]) {
    const names = others.slice(0, count), links = names.map((name, i) => ['Prüfen', name, i === at ? there : undefined])
    for (const { text, nearest, inside } of words(flowOf(['Prüfen', ...names], [...links, [names[at], 'Prüfen', back]]), box)) assert.ok(nearest > 3 && !inside, `${text}, ${at + 1} of ${count}, ${box.height}: ${nearest} ${inside}`)
  }
})
