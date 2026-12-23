import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Group, Mesh, MeshBasicMaterial, PointLight, Scene, Texture } from 'three'
import { loader } from '../src/addon/loader.mjs'
import { warmer } from '../src/addon/warm.mjs'
import { uploading } from '../src/texture.mjs'

/** A renderer that notes what it receives, and what is visible in a picture. */
function studio() {
  const scene = new Scene(), log = [], own = []
  const renderer = {
    initTexture: texture => log.push(texture.name),
    getScissor: target => target, getScissorTest: () => false, setScissor() {}, setScissorTest: isOn => own.push(isOn),
    render: () => scene.traverse(part => { if (part.name) log.push([part.name, part.visible, part.frustumCulled]) }),
  }
  return { scene, log, own, warm: warmer(renderer, scene) }
}

function chair() {
  const root = new Group(), hidden = new Group(), lamp = new PointLight()
  const map = Object.assign(new Texture(), { name: 'wood' })
  const leg = new Mesh(undefined, new MeshBasicMaterial({ map })), arm = new Mesh(undefined, new MeshBasicMaterial({ map }))
  Object.assign(leg, { name: 'leg' })
  Object.assign(arm, { name: 'arm' })
  Object.assign(lamp, { name: 'lamp', visible: false })
  hidden.visible = false
  root.add(leg, hidden.add(arm), lamp)
  return { root, hidden, leg, lamp }
}

test('textures and shaders of an item are on the graphics card before anybody sees it', async () => {
  const { scene, log, own, warm } = studio(), { root, hidden, leg, lamp } = chair()
  await warm(root)
  assert.deepEqual(log, ['wood', ['leg', true, false], ['arm', true, false], ['lamp', false, true]])
  assert.deepEqual(own, [true, false])
  assert.ok(!root.parent && !scene.children.length && !hidden.visible && leg.frustumCulled && !lamp.visible)
})

test('the lights of the last room are off while the next one is prepared', async () => {
  const { scene, log, warm } = studio(), last = new Group()
  scene.add(Object.assign(last, { name: 'last' }))
  await warm(new Group(), last)
  assert.ok(log.length === 1 && !log[0][1])
  assert.equal(last.visible, true)
})

test('an item that cannot be drawn leaves no trace', async () => {
  const { scene, own, warm } = studio(), root = new Group()
  root.traverse = undefined
  await assert.rejects(warm(root))
  assert.ok(!scene.children.length && own.at(-1) !== true)
})

test('a picture is on the graphics card before it counts as loaded', async () => {
  const sent = [], texture = new Texture(), renderer = { initTexture: given => sent.push(given) }
  const load = uploading(renderer, async (url, fail) => { fail(url); return texture })
  const heard = []
  assert.equal(await load('/a.png', url => heard.push(url)), texture)
  assert.deepEqual([sent, heard], [[texture], ['/a.png']])
})

test('an add-on is ready only when it is prepared', async () => {
  const steps = [], root = new Group()
  const load = loader(() => Promise.resolve({ default: () => ({ root }) }), async (...given) => { steps.push(given) }), last = new Group()
  await load.create('a', last)
  assert.deepEqual(steps, [[root, last]])
})
