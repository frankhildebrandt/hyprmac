import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Group, Mesh, PointLight, Scene } from 'three'
import { hideOthers } from '../src/room/shot.mjs'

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
