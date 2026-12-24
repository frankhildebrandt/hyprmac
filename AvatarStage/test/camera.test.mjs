import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Box3, PerspectiveCamera, Scene, Vector3 } from 'three'
import { body, framing, sight } from '../src/camera.mjs'
import { display } from '../src/display/display.mjs'
import { border, placeAt } from '../src/display/layout.mjs'
import { follow } from '../src/follow.mjs'
import { footing } from '../src/speech/subtitle.mjs'

const box = (...values) => new Box3(new Vector3(...values.slice(0, 3)), new Vector3(...values.slice(3)))
const wheel = { id: 'wheel', box: box(.65, 0, -.5, 1.75, 1.6, .1) }
const middle = { x: 0, z: 0 }

/** The outermost picture coordinates of a box. Everything within -1 and 1 is visible. */
function extent(camera, { min, max }) {
  camera.updateMatrixWorld()
  const corners = [min.x, max.x].flatMap(x => [min.y, max.y].flatMap(y => [min.z, max.z].map(z =>
    new Vector3(x, y, z).project(camera))))
  return new Box3().setFromPoints(corners)
}
function assertVisible(camera, target, label) {
  const { min, max } = extent(camera, target)
  assert.ok(min.x > -1 && min.y > -1 && max.x < 1 && max.y < 1, label + JSON.stringify([min, max]))
}

test('without props the automatic framing shows the whole figure', () => {
  const automatic = new PerspectiveCamera(), full = new PerspectiveCamera()
  const views = [[automatic, 'auto'], [full, 'full']].map(([camera, name]) => {
    const view = framing(camera)
    view.set(name, 0)
    view.place(middle, 9, 1)
    return camera.position.toArray()
  })
  assert.deepEqual(views[0], views[1])
})

test('the automatic framing holds the figure and every prop in any window', () => {
  for (const aspect of [.45, .85, 1.3, 2.4]) {
    for (const [name, props] of Object.entries({
      wheel: [wheel],
      both: [wheel, { id: 'left', box: box(-3, 0, -1, -2, 1, 0) }],
      tower: [{ id: 'tower', box: box(1, 0, -1, 3, 6, 1) }],
      front: [{ id: 'front', box: box(-1, 0, 2, 1, .5, 3) }],
    })) {
      const camera = new PerspectiveCamera(), view = framing(camera)
      view.set('auto', 0)
      view.place(middle, 0, aspect, 1.5, props)
      for (const { id, box } of props) assertVisible(camera, box, name + ' ' + id + ' ' + aspect)
      assertVisible(camera, box(-.42, 0, -.25, .42, 1.5, .25), name + ' figure ' + aspect)
    }
  }
})

test('the picture is centred on the group and not wider than needed', () => {
  const camera = new PerspectiveCamera(), view = framing(camera)
  view.set('auto', 0)
  view.place(middle, 0, .85, 1.5, [wheel])
  const { min, max } = extent(camera, box(-.42, 0, -.25, 1.75, 1.6, .1))
  assert.ok(Math.abs(min.x + max.x) < .1 && max.x > .75, JSON.stringify([min, max]))
})

test('a new prop moves the camera smoothly and a removed one brings it back', () => {
  const camera = new PerspectiveCamera(), view = framing(camera)
  view.set('auto', 0)
  const at = (time, props) => {
    view.place(middle, time, 1, 1.5, props)
    return camera.position.x
  }
  assert.equal(at(5, []), 0)
  assert.equal(at(6, [wheel]), 0)
  const halfway = at(6.5, [wheel]), end = at(9, [wheel])
  assert.ok(halfway > .05 && halfway < end)
  assert.equal(at(10, []), end)
  assert.equal(at(12, []), 0)
})

test('a chosen framing stays on the figure', () => {
  const camera = new PerspectiveCamera(), view = framing(camera)
  view.set('half', 0)
  view.place(middle, 9, 1, 1.5, [wheel])
  assert.equal(camera.position.x, 0)
})

test('in front of a photo everyone stands near the lower edge in any window', () => {
  for (const aspect of [.45, .85, 1.3, 2.4]) for (const props of [[], [wheel]]) {
    const camera = new PerspectiveCamera(), view = framing(camera)
    view.set('auto', 0)
    view.place(middle, 0, aspect, 1.5, props, true)
    const figure = box(-.42, 0, -.25, .42, 1.5, .25)
    assertVisible(camera, figure, 'figure ' + aspect)
    const { min } = extent(camera, figure)
    assert.ok(min.y < -.7, [aspect, props.length, min.y].join(' '))
  }
})

test('in a small room the camera stays inside and still shows everyone', () => {
  const figure = box(-.42, 0, -.25, .42, 1.5, .25)
  for (const aspect of [.6, 1, 1.8]) for (const [shot, props] of [['auto', [wheel]], ['wide', []], ['full', []]]) {
    const camera = new PerspectiveCamera(), view = framing(camera), label = shot + aspect
    view.set(shot, 0, 2.8)
    view.place(middle, 0, aspect, 1.5, props)
    assert.ok(camera.position.distanceTo(new Vector3(0, .8, 0)) < 3.2, label)
    for (const { box } of [{ box: figure }, ...props]) assertVisible(camera, box, label)
  }
})

test('in a small room everyone stays visible wherever the figure stands', () => {
  for (const z of [-1, .9, 2.5]) {
    const camera = new PerspectiveCamera(), view = framing(camera), subject = { x: 0, z }
    const sign = { id: 'sign', box: box(-1.2, 1.7, z - .2, 1.2, 3, z) }
    view.set('auto', 0, 4)
    view.place(subject, 9, .5625, 1.5, [sign])
    view.place(subject, 30, .5625, 1.5, [sign])
    assertVisible(camera, sign.box, `sign ${z}`)
    assertVisible(camera, body(subject, 1.5), `figure ${z}`)
  }
})

test('an upright display is never wider than a small room lets the camera see', () => {
  for (const size of [0, 1, 2]) {
    const { center, width, height, margin } = placeAt(size, .5625, 16 / 9, 'right', 1.5, sight(3.6, .5625))
    const camera = new PerspectiveCamera(), view = framing(camera)
    const panel = { id: 'display', margin, box: new Box3().setFromCenterAndSize(center, new Vector3(width + 2 * border, height + 2 * border, .2)) }
    view.set('auto', 0, 3.6)
    view.place(middle, 9, .5625, 1.5, [panel])
    view.place(middle, 30, .5625, 1.5, [panel])
    assertVisible(camera, panel.box, `display ${size}`)
  }
})

test('entering a small room moves the camera closer without a jump', () => {
  const camera = new PerspectiveCamera(), view = framing(camera)
  const at = time => { view.place(middle, time, 1); return [camera.position.z, camera.fov] }
  view.set('wide', 0)
  const far = at(5)
  view.set('wide', 6, 3)
  assert.deepEqual(at(6), far)
  const [halfway] = at(6.5), [near, angle] = at(9)
  assert.ok(halfway < far[0] && halfway > near && angle > far[1])
})

test('the figure steps aside for notices beside it', () => {
  const figure = box(-.42, 0, -.25, .42, 1.5, .25)
  for (const [shot, hasPhoto] of [['auto', false], ['auto', true], ['wide', false]]) for (const sign of [1, -1]) {
    const camera = new PerspectiveCamera(), view = framing(camera)
    view.set(shot, 0)
    const edges = side => {
      view.place(middle, 9, 1.4, 1.5, [], hasPhoto, { side: sign * side, top: .3 })
      const { min, max } = extent(camera, figure)
      return sign > 0 ? [min.x, max.x] : [-max.x, -min.x]
    }
    const [start, end] = edges(0)
    assert.ok(Math.abs(start + end) < .05)
    assert.ok(edges(.98)[1] < .06 && edges(.98)[0] > -1, shot + edges(.98))
    assert.ok(Math.abs(edges(1 - end)[1] - end) < .02, 'nothing moves without an overlap')
  }
})

test('a group and a narrow picture leave room above for notices', () => {
  const figure = box(-.42, 0, -.25, .42, 1.5, .25)
  for (const [aspect, props] of [[1.4, [wheel]], [.75, []], [.75, [wheel]]]) {
    const camera = new PerspectiveCamera(), view = framing(camera)
    view.set('auto', 0)
    const covered = { side: 1, top: .33 }
    view.place(middle, 9, aspect, 1.5, props, false, covered)
    for (const target of [figure, ...props.map(({ box }) => box)]) {
      assertVisible(camera, target, 'covered ' + aspect)
      assert.ok(extent(camera, target).max.y < 1 - 2 * .33 + .05, 'top ' + extent(camera, target).max.y)
    }
  }
})

test('the words at the lower edge of a tall window cover neither the figure nor the display', () => {
  const figure = box(-.42, 0, -.25, .42, 1.5, .25), above = { id: 'display', box: box(-1.4, 1.9, -1, 1.4, 3.5, -.8) }
  for (const aspect of [.5, .75, 1.05]) for (const props of aspect < 1 ? [[], [above]] : [[above]]) for (const top of [0, .4]) {
    const camera = new PerspectiveCamera(), view = framing(camera)
    view.set('auto', 0)
    view.place(middle, 9, aspect, 1.5, props, false, { side: top ? 1 : 0, top, bottom: .15 })
    for (const target of [figure, ...props.map(({ box }) => box)]) {
      const { min, max } = extent(camera, target)
      assert.ok(min.y > -1 + 2 * .15 - .03 && max.y < 1 - 2 * top + .05, `${aspect}, ${top}: ${min.y} to ${max.y}`)
    }
  }
})

test('a display stays readable and free when notices and words leave too little room', () => {
  const camera = new PerspectiveCamera(), view = framing(camera), above = { id: 'display', box: box(-1.4, 1.9, -1, 1.4, 3.5, -.8) }
  view.set('auto', 0)
  view.place(middle, 9, .7, 1.5, [above], false, { side: 1, top: .56, bottom: .15 })
  const { min, max } = extent(camera, above.box)
  assert.ok(max.y < 1 - 2 * .56 + .05 && max.y - min.y > .35, `${min.y} to ${max.y}`)
})

test('during a talk the camera glides slowly around the scene and loses nobody', () => {
  const figure = box(-.42, 0, -.25, .42, 1.5, .25)
  for (const aspect of [.7, 1.6]) {
    const camera = new PerspectiveCamera(), view = framing(camera)
    view.set('auto', 0)
    view.ride(true, 0)
    let last, least = Infinity, most = -Infinity
    for (let time = 5; time < 125; time += .1) {
      view.place(middle, time, aspect, 1.5, [wheel])
      for (const target of [figure, wheel.box]) assertVisible(camera, target, 'at ' + time)
      const side = Math.atan2(camera.position.x, camera.position.z)
      if (last !== undefined) assert.ok(Math.abs(side - last) < .0012, 'too fast at ' + time)
      last = side
      least = Math.min(least, side)
      most = Math.max(most, side)
    }
    assert.ok(most - least > .04, 'range ' + (most - least))
  }
})

test('the glide starts and ends softly and never moves a flat photo', () => {
  const camera = new PerspectiveCamera(), view = framing(camera)
  const at = (time, hasPhoto = false) => {
    view.place(middle, time, 1, 1.5, [], hasPhoto)
    return camera.position.clone()
  }
  const still = at(9)
  assert.deepEqual(at(19), still)
  view.ride(true, 20)
  assert.ok(at(20).distanceTo(still) < 1e-9 && at(20.2).distanceTo(still) < .01)
  assert.ok(at(31).distanceTo(still) > .01)
  view.ride(false, 40)
  assert.ok(at(50).distanceTo(still) < 1e-9)
  view.ride(true, 60)
  const photo = at(70, true)
  assert.deepEqual(at(77, true), photo)
})

test('opening and closing a cinema slide keeps the figure steady between frames at 60 fps', async () => {
  const aspect = 16 / 9
  for (const speech of [0, 2, Infinity]) {
    const camera = new PerspectiveCamera(), view = framing(camera), voice = follow(0, .9)
    const screen = display(new Scene(), assert.fail, async () => ({ image: { width: 1920, height: 1080 }, dispose() {} }))
    view.set('auto', 0)
    let last
    for (let frame = 0; frame <= 480; frame++) {
      const time = frame / 60
      if (time === speech) voice.go(1, time)
      if (time === 2 || time === 5) {
        screen.set(time === 2 ? { source: 'slide', size: 'cinema', side: 'right', zoom: 1 } : undefined)
        await screen.settled()
      }
      screen.draw(time, middle, 1.5, { aspect })
      const bottom = screen.space.isEmpty() ? 0 : footing(aspect) * voice.at(time)
      view.place(middle, time, aspect, 1.5, screen.boxes(), false, { bottom })
      camera.updateMatrixWorld()
      const feet = new Vector3().project(camera).y
      const height = new Vector3(0, 1.5, 0).project(camera).y - feet
      if (last) {
        assert.ok(Math.abs(height / last.height - 1) < .05, 'size at frame ' + frame)
        assert.ok(Math.abs(feet - last.feet) * 540 < 16, 'feet at frame ' + frame)
      }
      last = { feet, height }
    }
  }
})
