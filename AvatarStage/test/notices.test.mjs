import assert from 'node:assert/strict'
import { test } from 'node:test'
import { PerspectiveCamera, Scene } from 'three'
import { board } from '../src/notices/board.mjs'
import { notices } from '../src/notices/notices.mjs'
import { height, plate } from '../src/notices/plate.mjs'
import { surface } from './surface.mjs'

const note = (id, more = {}) => ({ id, title: id, kind: 'info', ...more })

test('a notice swings in and leaves when it is taken away', () => {
  const show = board()
  show.set([note('a')], 0)
  const [entering] = show.at(.2)
  assert.ok(entering.presence > 0 && entering.presence < 1)
  assert.equal(show.at(3)[0].presence, 1)
  show.set([], 4)
  assert.ok(show.at(4.2)[0].presence < 1)
  assert.deepEqual(show.at(6), [])
})

test('the newest notice is on top and the others make room smoothly', () => {
  const show = board()
  show.set([note('a')], 0)
  show.set([note('a'), note('b')], 5)
  const place = time => Object.fromEntries(show.at(time).map(({ id, row }) => [id, row]))
  assert.deepEqual(place(5), { a: 0, b: 0 })
  assert.ok(place(5.2).a > 0 && place(5.2).a < 1)
  assert.deepEqual(place(9), { a: 1, b: 0 })
  show.set([note('a')], 10)
  assert.deepEqual(place(14), { a: 0 })
})

test('notices in one column keep a visible distance', () => {
  const scene = new Scene(), shown = notices(scene, () => ({ texture: null, draw() {}, dispose() {} }))
  shown.set([note('a'), note('b')], 0)
  shown.draw(9, new PerspectiveCamera(26, 1.3), 'right')
  const [a, b] = scene.getObjectByName('Notices').children
  const glass = 1 - 2 * 34 / height, gap = Math.abs(a.position.y - b.position.y) / a.scale.y - glass
  assert.ok(gap > .06 && gap < .12, String(gap))
})

test('progress glides to its new value on the same notice', () => {
  const show = board()
  show.set([note('build', { progress: .2 })], 0)
  show.set([note('build', { progress: .8, title: 'Almost' })], 5)
  const [{ progress, notice }] = show.at(5.2)
  assert.ok(progress > .2 && progress < .8)
  assert.equal(notice.title, 'Almost')
  assert.equal(show.at(9)[0].progress, .8)
  assert.equal(show.at(9)[0].presence, 1)
})

test('a notice that comes back while it leaves turns around without a jump', () => {
  const show = board()
  show.set([note('a')], 0)
  show.set([], 5)
  const { presence } = show.at(5.2)[0]
  show.set([note('a')], 5.2)
  assert.ok(Math.abs(show.at(5.2)[0].presence - presence) < 1e-9)
  assert.equal(show.at(9)[0].presence, 1)
})

test('notices keep their size on the screen and stay inside the window', () => {
  const texture = {}, plate = () => ({ texture, draw() {}, dispose() {} })
  for (const aspect of [.5, 1, 2]) for (const [fov, distance] of [[26, 7], [70, 2]]) {
    const camera = new PerspectiveCamera(fov, aspect, .05, 120)
    camera.position.set(0, 1, distance)
    camera.updateProjectionMatrix()
    camera.updateMatrixWorld()
    const scene = new Scene(), shown = notices(scene, plate)
    shown.set([note('a'), note('b')], 0)
    shown.draw(5, camera, 'right')
    scene.updateMatrixWorld(true)
    const corners = scene.children[0].children.flatMap(({ geometry, matrixWorld }) => {
      geometry.computeBoundingBox()
      const { min, max } = geometry.boundingBox
      return [min, max].map(corner => corner.clone().applyMatrix4(matrixWorld).project(camera))
    })
    assert.equal(corners.length, 4)
    for (const { x, y } of corners) assert.ok(Math.abs(x) < 1 && Math.abs(y) < 1, [aspect, fov, x, y].join())
    assert.ok(Math.max(...corners.map(({ y }) => y)) > .7)
  }
})

test('the figure glances at a new notice for a moment', () => {
  const camera = new PerspectiveCamera(26, 1, .05, 120)
  const shown = notices(new Scene(), () => ({ texture: {}, draw() {}, dispose() {} }))
  const look = time => { shown.draw(time, camera, 'right'); return shown.attention?.look ?? 0 }
  assert.equal(look(0), 0)
  shown.set([note('a')], 1)
  assert.ok(look(1.8) > .8)
  assert.equal(look(6), 0)
  shown.set([note('a', { progress: .5 })], 7)
  assert.equal(look(7.8), 0)
})

test('visible notices glide away when the display opens on their side', () => {
  const camera = new PerspectiveCamera(26, 1.6, .05, 120)
  const scene = new Scene(), shown = notices(scene, () => ({ texture: {}, draw() {}, dispose() {} }))
  const x = (time, side) => { shown.draw(time, camera, side); return scene.children[0].children[0].position.x }
  shown.set([note('a')], 0)
  const right = x(5, 'right')
  assert.ok(right > 0)
  assert.equal(x(6, 'left'), right)
  assert.ok(Math.abs(x(6.3, 'left')) < right)
  assert.ok(Math.abs(x(9, 'left') + right) < 1e-9)
})

test('notices ask for room at their side and above while they are there', () => {
  const plate = () => ({ texture: {}, draw() {}, dispose() {} })
  const shown = notices(new Scene(), plate)
  assert.deepEqual(shown.covered(0, 1.4), { side: 0, top: 0 })
  shown.set([note('a')], 1)
  const early = shown.covered(1.3, 1.4), late = shown.covered(3, 1.4)
  assert.ok(early.side > 0 && early.side < late.side && late.side > .9 && late.side < 1.1)
  assert.ok(early.top > 0 && early.top < late.top && late.top < .25)
  shown.set([note('a'), note('b')], 4)
  const two = shown.covered(9, 1.4)
  assert.ok(two.top > late.top && two.side === late.side)
  shown.set([note('a'), note('b'), note('c')], 10)
  assert.deepEqual(shown.covered(15, 1.4), two)
  shown.set([], 20)
  assert.deepEqual(shown.covered(25, 1.4), { side: 0, top: 0 })
})

test('a notice calls when it arrives and again when it changes its kind', () => {
  const show = board()
  show.set([note('up', { progress: .5 })], 1)
  assert.equal(show.at(3)[0].call, 2)
  show.set([note('up', { progress: .9 })], 4)
  assert.equal(show.at(5)[0].call, 4)
  show.set([note('up', { progress: 1, kind: 'success' })], 6)
  assert.deepEqual([show.at(7)[0].call, show.at(7)[0].age], [1, 6])
})

test('every call sends a ripple in the colour of its kind through the grid', () => {
  const plate = () => ({ texture: {}, draw() {}, dispose() {} })
  const shown = notices(new Scene(), plate)
  assert.equal(shown.ripple(0), undefined)
  shown.set([note('a')], 1)
  shown.set([note('a'), note('b', { kind: 'error' })], 2)
  const { age, colour, strength, side } = shown.ripple(2.5)
  assert.deepEqual([age, colour, side], [.5, '#ff6b81', 1])
  assert.ok(strength > 0)
  shown.set([note('c'), note('d', { kind: 'success' })], 5)
  assert.equal(shown.ripple(5.5).colour, '#4fe3aa')
  assert.equal(shown.ripple(9), undefined)
})

test('the figure feels with the newest notice and calms down again', () => {
  const shown = notices(new Scene(), () => ({ texture: {}, draw() {}, dispose() {} }))
  const smile = time => shown.feeling(time)?.mouth?.[2] ?? 0
  assert.equal(shown.feeling(0), undefined)
  shown.set([note('a', { kind: 'success' })], 1)
  assert.ok(smile(1.1) < .05 && smile(2.5) > .2)
  assert.equal(shown.feeling(9), undefined)
  shown.set([note('a', { kind: 'error' })], 10)
  assert.ok(smile(11.5) < -.4)
})

test('a new notice with a used name calls for attention again', () => {
  for (const [removed, next] of [[8, 50], [8, 8.2]]) {
    const show = board()
    show.set([note('a', { progress: 1 })], 0)
    show.set([], removed)
    show.set([note('a', { progress: .1 })], next)
    const [{ call, progress }] = show.at(next + .1)
    assert.ok(call < .2 && progress <= .1)
  }
})

test('a notice shows how much of its time is left', () => {
  const show = board(), left = time => show.at(time)[0].left
  show.set([note('a', { seconds: 10 })], 0)
  assert.deepEqual([0, 5, 10].map(left), [1, .5, 0])
  show.set([{ seconds: 10, ...note('a') }, note('b', { seconds: 0 })], 6)
  assert.equal(left(7.5), .25)
  assert.equal(show.at(99)[1].left, 1)
  show.set([note('a', { seconds: 10, text: 'more' })], 8)
  assert.equal(left(8), 1)
})

test('beside a display four notices share the upper edge, next to the figure alone they stay on its free side', () => {
  const camera = new PerspectiveCamera(26, 1.32, .05, 120)
  const scene = new Scene(), shown = notices(scene, () => ({ texture: {}, draw() {}, dispose() {} }))
  const places = (time, isShared) => {
    shown.draw(time, camera, 'left', isShared)
    return scene.children[0].children.map(({ position, scale }) => ({ x: position.x, y: position.y, half: scale.x * 1280 / 340 / 2 }))
  }
  shown.set([note('a'), note('b'), note('c'), note('d')], 0)
  const alone = places(5, false)
  assert.ok(alone.every(({ x }) => x < 0) && new Set(alone.map(({ y }) => y)).size === 4)
  places(6, true)
  const shared = places(9, true), lowest = .5 - shown.covered(9, 1.32).top
  assert.equal(shared.filter(({ x }) => x < 0).length, 2)
  for (const { x, y, half } of shared) {
    assert.ok(y > lowest && Math.abs(x) + half < .66)
    assert.ok(Math.abs(x) > half)
  }
})

test('a long notice becomes smaller instead of losing its end', () => {
  const lines = notice => {
    const { context, written } = surface()
    plate(() => ({ getContext: () => context })).draw({ notice, age: 9, call: 9, left: 1, progress: notice.progress })
    return written
  }
  const words = 'Die Sicherung der Kundendatenbank ist fehlgeschlagen.', more = Array(4).fill(words).join(' ')
  for (const extra of [{}, { progress: .4 }]) {
    const long = lines({ title: words, text: more, kind: 'error', ...extra })
    assert.ok(long.length > 3 && long.every(({ text }) => !text.includes('…')), long.map(({ text }) => text).join('|'))
    assert.ok(long.every(({ y, size }) => y - size * .8 > (extra.progress ? 52 : 60) && y < height - (extra.progress ? 82 : 60)), JSON.stringify(long))
  }
  const path = '/Users/me/projects/stage/Sources/App/main.swift'
  assert.ok(lines({ title: 'Fehler', text: path, kind: 'error' }).some(({ text }) => text === path))
  const [title, text] = lines({ title: 'Tee ist fertig', text: 'In der Küche', kind: 'info' })
  assert.deepEqual([title.size, text.size], [62, 44])
})

test('the same notice begins its time again when it returns while it leaves', () => {
  const show = board()
  show.set([note('a', { seconds: 4 })], 0)
  show.set([], 4)
  show.set([note('a', { seconds: 4 })], 4.2)
  assert.ok(show.at(5.2)[0].left > .7)
})

test('in a tall window every notice gets room, but never much more than half of the picture', () => {
  const shown = notices(new Scene(), () => ({ texture: {}, draw() {}, dispose() {} }))
  shown.set(['a', 'b'].map(id => note(id)), 0)
  const two = shown.covered(5, .5).top
  shown.set(['a', 'b', 'c', 'd'].map(id => note(id)), 6)
  assert.ok(shown.covered(9, .5).top > two * 1.7)
  assert.equal(shown.covered(9, .8).top, .56)
})
