import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Fog, Group, Mesh, MeshBasicMaterial, PointLight, Scene, Texture } from 'three'
import { loader } from '../src/addon/loader.mjs'
import { warmer } from '../src/addon/warm.mjs'
import { uploading } from '../src/texture.mjs'

/** A renderer that notes what it receives. Its shaders need a moment. */
function studio() {
  const scene = new Scene(), log = [], own = []
  let target = null, questions = 0
  const names = () => {
    const list = []
    scene.traverseVisible(part => { if (part.isMesh && part.layers.mask) list.push(part.name) })
    return list
  }
  const renderer = {
    info: { programs: [{ isReady: () => ++questions > 2 }] },
    initTexture: texture => log.push(`texture ${texture.name}`),
    setRenderTarget: next => { target = next },
    compile: (parts, camera, stage) => {
      parts.traverseVisible(assert.fail)
      parts.traverse(({ name }) => log.push(`${target ? 'mirrored' : 'shader'} ${name}${stage.fog ? ' in fog' : ''}`))
    },
    getScissor: area => area, getScissorTest: () => false, setScissor() {}, setScissorTest: isOn => own.push(isOn),
    getContext: () => ({ getError() {} }),
    render: () => log.push(`draw ${names()}${questions > 2 ? '' : ' too early'}`),
  }
  return { scene, log, own, warm: warmer(renderer, scene) }
}

function chair() {
  const root = new Group(), hidden = new Group(), lamp = new PointLight()
  const map = Object.assign(new Texture(), { name: 'wood' })
  const leg = new Mesh(undefined, new MeshBasicMaterial({ map })), arm = new Mesh(undefined, new MeshBasicMaterial({ map }))
  Object.assign(leg, { name: 'leg' })
  Object.assign(arm, { name: 'arm' })
  lamp.visible = hidden.visible = false
  root.add(leg, hidden.add(arm), lamp)
  return { root, hidden, leg, lamp }
}

test('textures, shaders and every part of an item are on the graphics card before anybody sees it', async () => {
  const { scene, log, own, warm } = studio(), { root, hidden, leg, lamp } = chair()
  await warm(root)
  assert.deepEqual(log, ['texture wood', 'shader arm', 'shader leg', 'draw arm', 'draw leg'])
  assert.equal(own.at(-1), false)
  assert.ok(!root.parent && !scene.children.length && !hidden.visible && leg.frustumCulled && !lamp.visible && leg.layers.mask === 1)
})

test('a mirror needs the shaders of everything it shows and stays in every picture', async () => {
  const { log, warm } = studio(), { root } = chair()
  root.add(Object.assign(new Mesh(), { name: 'mirror', onBeforeRender() {} }))
  await warm(root)
  const count = kind => log.filter(entry => entry.startsWith(kind)).length
  assert.deepEqual([count('shader'), count('mirrored')], [3, 3])
  assert.deepEqual(log.filter(entry => entry.startsWith('draw')), ['draw mirror', 'draw arm,mirror', 'draw leg,mirror'])
})

test('the lights and the fog of the last room are off while the next one is prepared', async () => {
  const { scene, log, warm } = studio(), last = Object.assign(new Group(), { name: 'last' }), fog = new Fog(0x223344)
  const next = new Group().add(Object.assign(new Mesh(), { name: 'floor' }))
  let isLit
  next.addEventListener('added', () => { isLit = scene.fog !== null })
  scene.add(last)
  scene.fog = fog
  await warm(next, last)
  assert.deepEqual([log, isLit], [['shader floor', 'draw floor'], false])
  assert.deepEqual([last.visible, scene.fog], [true, fog])
})

test('a prop is prepared in the fog of the room', async () => {
  const { scene, log, warm } = studio()
  scene.fog = new Fog(0x223344)
  await warm(chair().root)
  assert.equal(log[1], 'shader arm in fog')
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
  assert.deepEqual(steps, [[root, last, 'a']])
})
