import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Box3, BoxGeometry, Color, Fog, Group, Matrix4, Mesh, PerspectiveCamera, PointLight, Raycaster, Scene, Vector3 } from 'three'
import { hideOthers, photographer, present } from '../src/room/shot.mjs'
import { framing } from '../src/camera.mjs'
import { display } from '../src/display/display.mjs'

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
  const panel = new Mesh(), room = new Mesh(), scene = new Scene(), camera = new PerspectiveCamera()
  scene.add(panel, room)
  const tint = scene.background = new Color()
  const seen = []
  const renderer = {
    autoClear: true, shadowMap: { autoUpdate: true },
    render(root, view) {
      assert.equal(view, camera)
      seen.push([room.visible, panel.visible, root.background === tint, this.autoClear, this.shadowMap.autoUpdate])
    },
    clearDepth() { seen.push('depth') },
  }
  present(renderer, scene, camera)
  present(renderer, scene, camera, [room])
  assert.deepEqual(seen, [
    [true, true, true, true, true], [true, false, true, true, true], 'depth', [false, true, false, false, false],
  ])
  renderer.render = root => { if (!root.background) throw new Error('render failed') }
  assert.throws(() => present(renderer, scene, camera, [room]), /render failed/)
  assert.ok(room.visible && panel.visible && scene.background === tint && renderer.autoClear && renderer.shadowMap.autoUpdate)
})

test('a gallery plinth yields to the cinema slide while a prop in front stays visible', async () => {
  const scene = new Scene(), camera = new PerspectiveCamera(), lens = framing(camera)
  const screen = display(scene, assert.fail, async () => ({ image: { width: 1920, height: 1080 }, dispose() {} }))
  screen.set({ source: 'slide', size: 'cinema', side: 'right', zoom: 1 })
  await screen.settled()
  const mark = new Vector3(), gallery = { minX: -5, maxX: 5, minZ: -1 }
  for (const time of [0, 2]) screen.draw(time, mark, 16 / 9, 1.5, gallery)
  const room = new Group(), plinth = new Mesh(new BoxGeometry(.42, .9, .42))
  plinth.position.set(1.7, .45, -1.5)
  const prop = new Mesh(new BoxGeometry(.65, 1.5, .15))
  prop.position.set(1.5, .75, 0)
  prop.castShadow = true
  scene.add(room.add(plinth), prop)
  lens.set('auto', 0)
  lens.place(mark, 2, 16 / 9, 1.5, [...screen.boxes(), { id: 'wheel', box: new Box3().setFromObject(prop) }])
  camera.updateMatrixWorld()
  const glass = scene.getObjectByName('Glass')

  /** Sample the depth buffer along a camera ray, respecting clears between passes. */
  function sample(point, separate = true) {
    const ray = new Raycaster()
    ray.setFromCamera(point.clone().project(camera), camera)
    let nearest = Infinity, visible
    const renderer = {
      autoClear: true, shadowMap: { autoUpdate: true },
      clearDepth() { nearest = Infinity },
      render(root) {
        if (this.autoClear || root.background?.isColor) {
          this.clearDepth()
          visible = undefined
        }
        root.updateMatrixWorld()
        root.traverseVisible(mesh => {
          if (![prop, glass, plinth].includes(mesh)) return
          const hit = ray.intersectObject(mesh, false)[0]
          if (!hit || hit.distance > nearest) return
          if (mesh.material.depthWrite) nearest = hit.distance
          if (mesh.material.colorWrite) visible = mesh
        })
      },
    }
    present(renderer, scene, camera, separate && screen.foreground && [room])
    return visible
  }
  assert.ok(sample(plinth.position, false) === plinth, 'the plinth intersects the glass')
  assert.ok(sample(prop.position) === prop, 'the prop covers the slide')
  assert.ok(sample(plinth.position) === glass, 'the slide covers the plinth')
})

test('the presenter casts shadows on the room even if drawing it fails', () => {
  const scene = new Scene(), room = new Mesh(), presenter = new Mesh()
  scene.add(room, presenter)
  presenter.castShadow = true
  const renderer = {
    autoClear: true, shadowMap: { autoUpdate: true },
    render() {
      assert.ok(presenter.visible && this.shadowMap.autoUpdate, 'the presenter still casts a shadow')
      assert.ok(!presenter.material.colorWrite && !presenter.material.depthWrite)
      throw new Error('room failed')
    },
  }
  assert.throws(() => present(renderer, scene, new PerspectiveCamera(), [room]), /room failed/)
  assert.ok(presenter.visible && presenter.material.colorWrite && presenter.material.depthWrite)
})
