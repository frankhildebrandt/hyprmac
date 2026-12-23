import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Box3, BoxGeometry, Group, Mesh, PerspectiveCamera, PlaneGeometry, Scene, Vector3 } from 'three'
import { effects } from '../src/effects/effects.mjs'
import { present } from '../src/room/shot.mjs'

/** One particle in front of the glass, another behind a plinth beside it. Both lie at z = 0. */
function sample(name) {
  const scene = new Scene(), camera = new PerspectiveCamera(26, 942 / 554)
  camera.position.z = 6
  camera.updateMatrixWorld()
  const actors = new Group(), presentation = new Group()
  const room = new Mesh(new BoxGeometry(.42, .9, .42))
  room.position.set(-1, 0, 1)
  const display = new Mesh(new PlaneGeometry(2, 2))
  display.position.set(1, 0, -1.6)
  display.material.transparent = true
  display.renderOrder = 2
  scene.add(room, actors, presentation.add(display))
  const particles = new Group()
  presentation.add(particles)
  const playing = effects(particles)
  playing.set(undefined, 0)
  playing.set({ name, serial: 1 }, 1)
  playing.draw(2.65, camera, { mark: new Vector3(), height: 1.5 }, 554, new Box3().setFromObject(display))

  let beside = Infinity, onSlide = Infinity
  const point = display.position.clone().project(camera), outside = room.position.clone().project(camera)
  const samples = [], painted = []
  const renderer = {
    autoClear: true, shadowMap: { autoUpdate: true },
    clearDepth() { beside = onSlide = Infinity },
    render(root) {
      const meshes = []
      root.traverseVisible(mesh => { if (mesh.isMesh || mesh.isPoints) meshes.push(mesh) })
      for (const mesh of meshes.sort((a, b) => a.renderOrder - b.renderOrder)) {
        const { material } = mesh
        if (mesh === room && material.depthWrite) beside = camera.position.z - room.position.z
        if (mesh === display && material.depthWrite) onSlide = camera.position.z - display.position.z
        if (!material.colorWrite) continue
        if (mesh === room) painted.push('room')
        if (mesh === display) painted.push('display')
        if (!material.uniforms?.page) continue
        painted.push(name)
        const { x, y, z, w } = material.uniforms.page.value
        assert.ok(point.x > x + .05 && point.x < z - .05 && point.y > y + .05 && point.y < w - .05)
        assert.ok(outside.x < x)
        assert.match(material.vertexShader, /mix\(1\., \.2, inside/)
        samples.push({ inFront: camera.position.z < onSlide && onSlide < Infinity, behindPlinth: camera.position.z > beside })
      }
    },
  }
  present(renderer, scene, camera, actors, presentation, { room, display })
  assert.deepEqual(painted, ['room', 'display', name])
  assert.deepEqual(samples, [{ inFront: true, behindPlinth: true }])
  assert.ok(display.visible && room.material.colorWrite && renderer.autoClear && renderer.shadowMap.autoUpdate)
}

test('each particle cloud crosses a floating slide once and still passes behind the scenery beside it', () => {
  for (const name of ['confetti', 'fireworks', 'snow', 'sparkle']) sample(name)
})
