import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Matrix4, Vector3 } from 'three'
import { face, origins, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { emergence, solids, standing } from '../src/display/solid.mjs'
import { surface } from './surface.mjs'

const simple = { title: 'Umsatz', chart: { kind: 'bars', solid: true, values: [{ label: 'Q1', value: 2 }, { label: 'Q2', value: 4 }] } }
const several = { chart: { kind: 'bars', solid: true, series: ['Nord', 'Süd'], values: [{ label: 'Q1', values: [2, 1] }, { label: 'Q2', values: [4, 2] }] } }

function drawn(content, time = 30, focus) {
  const now = moment()
  now.set({ values: values(content), origins: origins(content), count: content.chart?.values.length ?? 0, focus }, 0)
  const { context, written } = surface()
  return { blocks: face(context, content, now.at(time), 'de'), written }
}
const blocks = (...args) => drawn(...args).blocks

test('only a solid chart has blocks, one for every bar', () => {
  assert.equal(blocks({ chart: { ...simple.chart, solid: undefined } }).length, 0)
  assert.equal(blocks({ title: 'Nur Text' }).length, 0)
  const [first, second] = blocks(simple)
  assert.ok(Math.abs(second.height / first.height - 2) < .01 && second.x > first.x + first.width)
  assert.ok(Math.abs(first.y + first.height - second.y - second.height) < 1, 'they stand on one line')
})

test('every part of a series is a block, side by side or on top of each other', () => {
  assert.equal(blocks(several).length, 4)
  const [low, high] = blocks({ chart: { ...several.chart, stacked: true } })
  assert.ok(Math.abs(high.y + high.height - low.y) < 5 && low.x === high.x && low.colour !== high.colour)
})

test('the names stay readable below the blocks', () => {
  for (const content of [simple, several]) {
    const { blocks, written } = drawn(content), name = written.find(({ text }) => text === 'Q1')
    assert.ok(name.y - name.size - blocks[0].y - blocks[0].height > 18, JSON.stringify([name, blocks[0]]))
  }
})

test('blocks grow with their bars and step back beside the chosen one', () => {
  assert.ok(blocks(simple, .9).reduce((sum, { height }) => sum + height, 0) < blocks(simple).reduce((sum, { height }) => sum + height, 0))
  const [first, second] = blocks(simple, 30, 2)
  assert.ok(first.light < second.light && second.light === 1)
})

test('blocks come out of an open glass and sink back for a detail or another slide', () => {
  const still = { reveal: 1, retire: 0, fraction: 1, view: { size: 1 } }
  assert.equal(emergence(still), 1)
  assert.equal(emergence({ ...still, reveal: .5 }), 0)
  assert.equal(emergence({ ...still, view: { size: .5 } }), 0)
  assert.equal(emergence({ ...still, outgoing: {}, fraction: .4 }), 0)
  const rising = emergence({ ...still, outgoing: {}, fraction: .85 })
  assert.ok(rising > 0 && rising < 1)
})

test('the blocks of the last slide sink back before those of the next one come out', () => {
  const now = { reveal: 1, retire: 0, view: { size: 1 }, texture: 'next', outgoing: { texture: 'last', view: { size: 1 } } }
  assert.deepEqual(standing({ ...now, fraction: 0 }), { texture: 'last', emerged: 1 })
  const [sinking, rising] = [.15, .85].map(fraction => standing({ ...now, fraction }))
  assert.ok(sinking.texture === 'last' && sinking.emerged > 0 && sinking.emerged < 1)
  assert.ok(rising.texture === 'next' && rising.emerged > 0 && rising.emerged < 1)
  assert.equal(standing({ ...now, fraction: .4 }).emerged, 0)
  assert.equal(standing({ ...now, fraction: 0, outgoing: { texture: 'last', view: { size: .5 } } }).emerged, 0)
  assert.deepEqual(standing({ ...now, fraction: 1, outgoing: undefined }), { texture: 'next', emerged: 1 })
})

test('a block covers its painted bar and stands in front of the glass', () => {
  const group = solids(), at = new Matrix4()
  group.show([{ x: 960, y: 540, width: 192, height: 108, colour: '#ffffff', light: 1 }], 1, { width: 2, height: 1 })
  assert.equal(group.mesh.count, 1)
  group.mesh.getMatrixAt(0, at)
  const corner = new Vector3(-.5, .5, 0).applyMatrix4(at), front = new Vector3(0, 0, 1).applyMatrix4(at)
  assert.ok(Math.abs(corner.x) < 1e-6 && Math.abs(corner.y) < 1e-6 && front.z > .02, JSON.stringify([corner, front]))
  group.show([], 1, { width: 2, height: 1 })
  assert.equal(group.mesh.visible, false)
})
