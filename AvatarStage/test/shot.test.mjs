import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Fog, Group, Matrix4, Mesh, PerspectiveCamera, PointLight, Scene } from 'three'
import { hideOthers, photographer, present } from '../src/room/shot.mjs'

test('only the kept parts are photographed, under all lights', () => {
  const scene = new Scene(), wall = new Mesh(), room = new Group(), figure = new Group()
  const chair = new Mesh(), head = new Mesh(), lamp = new PointLight(), hidden = new Mesh()
  hidden.visible = false
  room.add(chair)
  figure.add(head.add(new Mesh()), lamp, hidden)
  scene.add(wall, room, figure)
  const show = hideOthers(scene, [wall, room])
  assert.deepEqual([wall, chair, head, lamp].map(part => part.visible), [true, true, false, true])
  show()
  assert.deepEqual([head, hidden].map(part => part.visible), [true, false])
})

test('a room is photographed in its own fog', () => {
  const scene = new Scene(), room = Object.assign(new Group(), { fog: new Fog(0x223344) }), seen = []
  const renderer = {
    getDrawingBufferSize: size => size.set(8, 6), copyFramebufferToTexture() {},
    render: () => seen.push(scene.fog),
  }
  const photograph = photographer(renderer, scene, new PerspectiveCamera())
  const uniforms = { picture: {}, view: { value: new Matrix4() } }
  photograph([], uniforms, () => {}, room)
  photograph([], uniforms, () => {})
  assert.deepEqual([...seen, scene.fog], [room.fog, null, null])
})

test('only an obstructed display needs a second pass in front of the scenery', () => {
  const panel = new Group(), scene = new Scene(), camera = new PerspectiveCamera()
  scene.add(panel)
  const seen = []
  const renderer = {
    autoClear: true, shadowMap: { autoUpdate: true },
    render(root, view) {
      assert.equal(view, camera)
      seen.push([root === scene ? 'room' : 'panel', panel.visible, this.autoClear, this.shadowMap.autoUpdate])
    },
    clearDepth() { seen.push('depth') },
  }
  present(renderer, scene, camera)
  present(renderer, scene, camera, panel)
  assert.deepEqual(seen, [
    ['room', true, true, true], ['room', false, true, true], 'depth', ['panel', true, false, false],
  ])
  renderer.render = root => { if (root === panel) throw new Error('render failed') }
  assert.throws(() => present(renderer, scene, camera, panel), /render failed/)
  assert.ok(panel.visible && renderer.autoClear && renderer.shadowMap.autoUpdate)
})
