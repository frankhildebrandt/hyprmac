import assert from 'node:assert/strict'
import { test } from 'node:test'
import {
  AdditiveBlending, Box3, BoxGeometry, Color, DataTexture, DoubleSide, Fog, Group, Matrix4, Mesh, MeshBasicMaterial, MeshPhysicalMaterial,
  PerspectiveCamera, PointLight, Raycaster, Scene, ShaderMaterial, ShadowMaterial, Vector3,
} from 'three'
import { hideOthers, photographer, present } from '../src/room/shot.mjs'
import { framing } from '../src/camera.mjs'
import { display } from '../src/display/display.mjs'
import { spots } from '../src/room/spots.mjs'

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

test('only an obstructed display needs a separate depth pass', () => {
  const panel = new Mesh(), room = new Mesh(), scene = new Scene(), camera = new PerspectiveCamera()
  const marker = new MeshBasicMaterial({ transparent: true, depthWrite: false, alphaTest: .1, map: new DataTexture() })
  const actors = new Group().add(new Mesh(new BoxGeometry(), marker))
  scene.add(panel, room, actors)
  const tint = scene.background = new Color()
  const seen = []
  const renderer = {
    autoClear: true, shadowMap: { autoUpdate: true },
    render(root, view) {
      assert.equal(view, camera)
      seen.push([root === scene && room.visible, panel.visible, root.background === tint, this.autoClear, this.shadowMap.autoUpdate])
    },
    clearDepth() { seen.push('depth') },
  }
  present(renderer, scene, camera)
  present(renderer, scene, camera, actors, panel)
  assert.deepEqual(seen, [
    [true, true, true, true, true], [true, false, true, true, true], 'depth',
    [false, false, false, false, false], [false, true, false, false, false],
  ])
  renderer.render = root => {
    if (!root.background) throw new Error('render failed')
    assert.ok(!marker.depthWrite && marker.colorWrite && marker.alphaTest === .1)
  }
  assert.throws(() => present(renderer, scene, camera, actors, panel), /render failed/)
  assert.ok(!marker.depthWrite && marker.colorWrite && marker.alphaTest === .1)
  assert.ok(room.visible && panel.visible && scene.background === tint && renderer.autoClear && renderer.shadowMap.autoUpdate)
})

async function galleryView(side = 'right') {
  const sign = side === 'right' ? 1 : -1
  const scene = new Scene(), camera = new PerspectiveCamera(), lens = framing(camera)
  const actors = new Group(), presentation = new Group()
  const screen = display(presentation, assert.fail, async () => ({ image: { width: 1920, height: 1080 }, dispose() {} }))
  screen.set({ source: 'slide', size: 'cinema', side, zoom: 1 })
  await screen.settled()
  const mark = new Vector3(), gallery = { minX: -5, maxX: 5, minZ: -1 }
  for (const time of [0, 2]) screen.draw(time, mark, { height: 1.5 }, { aspect: 16 / 9, room: gallery })
  const room = new Group(), plinth = new Mesh(new BoxGeometry(.42, .9, .42))
  plinth.position.set(sign * 1.7, .45, -1.5)
  const prop = new Mesh(new BoxGeometry(.65, 1.5, .15))
  prop.position.set(sign * 1.5, .75, 0)
  prop.castShadow = true
  const opposite = plinth.clone(), hidden = new Mesh(new BoxGeometry(.09, .27, .11))
  opposite.position.x = -sign * 1.7
  hidden.position.set(-sign * 1.7, .34, -2)
  scene.add(room.add(plinth, opposite), actors.add(prop, hidden), presentation)
  lens.set('auto', 0)
  const props = [prop, hidden].map(mesh => ({ id: mesh.id, box: new Box3().setFromObject(mesh) }))
  lens.place(mark, 2, 16 / 9, 1.5, [...screen.boxes(), ...props])
  camera.updateMatrixWorld()
  const glass = presentation.getObjectByName('Glass')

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
          if (![prop, glass, plinth, opposite, hidden].includes(mesh)) return
          const hit = ray.intersectObject(mesh, false)[0]
          if (!hit || hit.distance > nearest) return
          const alpha = mesh.material.map?.image.data[3] ?? 255
          if (mesh.material.opacity * alpha / 255 < mesh.material.alphaTest) return
          if (mesh.material.depthWrite) nearest = hit.distance
          if (mesh.material.colorWrite) visible = mesh
        })
      },
    }
    present(renderer, scene, camera, actors, separate && screen.foreground && presentation)
    return visible
  }
  return { sample, plinth, hidden, opposite, prop, glass }
}

test('a gallery plinth yields to the cinema slide while a prop in front stays visible', async () => {
  const { sample, plinth, hidden, opposite, prop, glass } = await galleryView()
  assert.ok(sample(plinth.position, false) === plinth, 'the plinth intersects the glass')
  assert.ok(sample(hidden.position, false) === opposite, 'the left plinth hides the small prop without a display pass')
  assert.ok(sample(hidden.position) === opposite, 'a slide on the right leaves the left plinth intact')
  assert.ok(sample(prop.position) === prop, 'the prop covers the slide')
  assert.ok(sample(plinth.position) === glass, 'the slide covers the plinth')
})

test('a translucent marker in front of either slide stays visible without writing depth in the room', async () => {
  for (const side of ['left', 'right']) {
    const { prop, sample, glass } = await galleryView(side)
    prop.material = new MeshBasicMaterial({ transparent: true, opacity: .61, side: DoubleSide, depthWrite: false })
    for (const order of [2, 3]) {
      prop.renderOrder = order
      assert.ok(sample(prop.position) === prop, side + ' marker at order ' + order)
      assert.ok(!prop.material.depthWrite && prop.material.colorWrite)
    }
    prop.position.z = -2
    assert.ok(sample(prop.position) === glass, 'the same marker behind the slide stays hidden')
  }
})

test('faint props, effects and shadow receivers leave no holes in the slide', async () => {
  const { prop, glass, sample } = await galleryView()
  const clear = { transparent: true, depthWrite: false }
  for (const material of [
    new MeshBasicMaterial({ ...clear, opacity: 0 }),
    new MeshBasicMaterial({ ...clear, opacity: .1 }),
    new ShaderMaterial({ ...clear, fragmentShader: 'void main() { gl_FragColor = vec4(0.); }' }),
    new ShadowMaterial(clear),
    new MeshBasicMaterial({ ...clear, blending: AdditiveBlending }),
    new MeshPhysicalMaterial({ ...clear, transmission: 1 }),
  ]) {
    prop.material = material
    assert.ok(sample(prop.position) === glass, material.type)
  }
})

test('a textured marker protects its painted pixels and keeps its cutouts', async () => {
  const { prop, glass, sample } = await galleryView()
  const map = new DataTexture(new Uint8Array([0, 255, 255, 0]), 1, 1)
  prop.material = new MeshBasicMaterial({ map, transparent: true, opacity: .61, depthWrite: false })
  assert.ok(sample(prop.position) === glass, 'the clear texel leaves the slide readable')
  map.image.data[3] = 255
  assert.ok(sample(prop.position) === prop, 'the cyan texel stays in front')
  assert.equal(prop.material.alphaTest, 0)
  prop.material.alphaTest = .7
  assert.ok(sample(prop.position) === glass, 'a stricter cutout still applies')
  assert.equal(prop.material.alphaTest, .7)
})

test('the presenter casts shadows on the room even if drawing it fails', () => {
  const scene = new Scene(), room = new Mesh(), presenter = new Mesh()
  const panel = new Group()
  scene.add(room, presenter, panel)
  presenter.castShadow = true
  const renderer = {
    autoClear: true, shadowMap: { autoUpdate: true },
    render() {
      assert.ok(presenter.visible && this.shadowMap.autoUpdate, 'the presenter still casts a shadow')
      assert.ok(presenter.material.colorWrite && presenter.material.depthWrite)
      throw new Error('room failed')
    },
  }
  assert.throws(() => present(renderer, scene, new PerspectiveCamera(), presenter, panel), /room failed/)
  assert.ok(panel.visible && presenter.visible && presenter.material.colorWrite && presenter.material.depthWrite)
})

test('light shafts, mirrors and transmission see the whole scene only once', () => {
  const scene = new Scene(), actors = new Group(), presentation = new Group()
  const mirror = new Mesh(), glass = new Mesh(new BoxGeometry(), new MeshPhysicalMaterial({ transmission: .9 }))
  const room = new Mesh(), figure = new Mesh()
  scene.add(room, actors.add(figure, mirror, glass), presentation)
  spots(scene, new Color()).light([{ id: 'key', x: 0, y: 3, z: 1, targetX: 0, targetY: 0, targetZ: 0,
    angle: 40, intensity: 1, color: '#ffffff', beam: 1 }], 0)
  const shaft = scene.getObjectByName('Spot_key_Haze')
  const seen = []
  const reflect = () => seen.push('mirror')
  mirror.onBeforeRender = reflect
  const renderer = {
    autoClear: true, shadowMap: { autoUpdate: true }, clearDepth() {},
    render(root) {
      root.traverseVisible(part => {
        if (!part.isMesh) return
        if (part === shaft) {
          assert.ok(room.visible && figure.material.depthWrite)
          seen.push('shaft')
        }
        part.onBeforeRender()
        if (part.material.transmission > 0) seen.push('transmission')
      })
      if (!this.autoClear) throw new Error('display failed')
    },
  }
  assert.throws(() => present(renderer, scene, new PerspectiveCamera(), actors, presentation), /display failed/)
  assert.deepEqual(seen, ['mirror', 'transmission', 'shaft'])
  assert.equal(mirror.onBeforeRender, reflect)
  assert.equal(glass.material.transmission, .9)
  assert.ok(shaft.visible && glass.material.colorWrite && figure.material.colorWrite)
})

test('a foreground prop covers opaque chart bars regardless of material order', () => {
  const panel = new Group().add(new Mesh()), actors = new Group().add(new Mesh())
  const scene = new Scene().add(panel, actors)
  let depth = Infinity, visible
  const renderer = {
    autoClear: true, shadowMap: { autoUpdate: true },
    clearDepth() { depth = Infinity },
    render(root) {
      const meshes = []
      root.traverseVisible(part => { if (part.isMesh) meshes.push(part) })
      for (const mesh of meshes.sort((a, b) => a.material.id - b.material.id)) {
        const distance = mesh.parent === actors ? 2 : 3
        if (distance > depth) continue
        if (mesh.material.depthWrite) depth = distance
        if (mesh.material.colorWrite) visible = mesh.parent
      }
    },
  }
  present(renderer, scene, new PerspectiveCamera(), actors, panel)
  assert.ok(visible === actors)
})

test('the lit display pass keeps nested lights and restores the room after a failed draw', () => {
  const scene = new Scene(), camera = new PerspectiveCamera(), actors = new Group()
  const panel = new Group(), lamp = new PointLight(), cover = new Mesh().add(lamp)
  const mirror = new Mesh(), particles = new Mesh(), housing = new Mesh()
  scene.add(cover, mirror, actors, panel.add(housing, particles))
  const background = scene.background = new Color()
  const fog = scene.fog = new Fog(0xffffff)
  const env = scene.environment = new DataTexture()
  const renderer = {
    autoClear: true, shadowMap: { autoUpdate: true }, clearDepth() {},
    render(root) {
      if (!panel.visible) return
      const seen = []
      root.traverseVisible(part => { if (part.layers.test(camera.layers)) seen.push(part) })
      assert.ok(seen.includes(lamp) && seen.includes(housing))
      assert.ok(!seen.includes(cover) && !seen.includes(mirror) && !seen.includes(particles))
      assert.ok(root.environment === env && root.fog === fog && !root.background)
      throw new Error('jammed')
    },
  }
  assert.throws(() => present(renderer, scene, camera, actors, panel, { room: cover, display: housing }, true), /jammed/)
  assert.ok(scene.background === background && cover.visible && cover.layers.mask === 1)
  assert.ok(mirror.visible && particles.visible && housing.visible && renderer.autoClear && renderer.shadowMap.autoUpdate)
})
