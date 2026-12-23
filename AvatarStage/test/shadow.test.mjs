import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Box3, BoxGeometry, Color, Group, Mesh, Scene, Vector3 } from 'three'
import { castOnFloor, footprint } from '../src/room/shadow.mjs'
import { spots } from '../src/room/spots.mjs'

const box = (...values) => new Box3(new Vector3(...values.slice(0, 3)), new Vector3(...values.slice(3)))
const sun = new Vector3(-3.3, 6.4, 4)
const figure = box(-.42, 0, -.25, .42, 1.5, .25)

test('the figure alone keeps the sharp shadow of a small area', () => {
  assert.equal(footprint([figure], sun).span, 4.8)
})

test('the shadow area holds every object with its whole shadow', () => {
  const objects = [figure, box(1, 0, -1, 4, 4, 0), box(-5, 0, 6, -4, 1, 7)]
  const { x, z, span, height } = footprint(objects, sun)
  for (const { min, max } of objects) {
    assert.ok(height > max.y)
    for (const px of [min.x, max.x]) for (const pz of [min.z, max.z]) for (const y of [0, max.y]) {
      assert.ok(Math.abs(px - y * sun.x / sun.y - x) < span / 2 - .2)
      assert.ok(Math.abs(pz - y * sun.z / sun.y - z) < span / 2 - .2)
    }
  }
})

test('only parts that cast a shadow need room for one', () => {
  const root = new Group(), wall = new Mesh(new BoxGeometry(20, 5, .1)), lamp = new Mesh(new BoxGeometry(1, 2, 1))
  lamp.castShadow = true
  lamp.position.set(3, 1, 0)
  const shade = castOnFloor(root.add(wall, lamp))
  assert.deepEqual([shade.min.toArray(), shade.max.toArray()], [[2.5, 0, -.5], [3.5, 2, .5]])
})

test('every lamp is always part of the shaders, but one without a cue is dark and draws no shadow', () => {
  const scene = new Scene(), lamps = spots(scene, new Color())
  const cue = { id: 'a', x: 0, y: 3, z: 0, targetX: 0, targetY: 0, targetZ: 0, angle: 40, intensity: 1, color: '#ffffff', beam: .5 }
  const seen = () => {
    const list = []
    scene.traverseVisible(part => { if (part.isSpotLight) list.push([part.intensity > 0, part.shadow.autoUpdate]) })
    return list
  }
  const floor = scene.getObjectByName('SpotFloor')
  lamps.light([cue], 0)
  assert.deepEqual([seen(), floor.visible], [[[true, true], [false, false], [false, false]], true])
  lamps.light([], 1)
  assert.deepEqual([seen(), floor.visible], [[[false, false], [false, false], [false, false]], false])
})
