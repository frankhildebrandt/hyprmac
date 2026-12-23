/** The presenter that ships with HyprAvatar. A figure exposes its root and draws whole poses. */
import { Group, MathUtils } from 'three'
import { joint, oval } from '../shape.mjs'
import { arm } from './arm.mjs'
import { eyes } from './eyes.mjs'
import { gills } from './gills.mjs'
import { head } from './head.mjs'
import { hipHeight, legs, sink } from './legs.mjs'
import { mouth } from './mouth.mjs'
import { palette } from './palette.mjs'
import { tail } from './tail.mjs'
import { torso } from './torso.mjs'

const { degToRad } = MathUtils
export const standing = { phase: 0, stride: 0 }

/** sits tells that it follows step.sit and can sit down on a seat. */
export function figure() {
  const root = new Group()
  root.name = 'Axo'
  const material = palette()
  const hips = joint(root, 'Hips', [0, hipHeight, 0])
  oval(hips, 'Seat', material.trousers, [0, .03, 0], [.146, .082, .118])
  const waist = joint(hips, 'Waist', [0, .03, 0])
  const chest = joint(waist, 'Chest', [0, .238, 0])
  torso(chest, material)
  const neck = joint(chest, 'Neck', [0, .232, 0])
  const skull = head(neck, material)
  const look = eyes(skull, material), speak = mouth(skull, material), fan = gills(skull, material)
  const walk = legs(hips, material), wag = tail(hips, material)
  const right = arm(chest, -1, material), left = arm(chest, 1, material)
  const turn = (node, angles) => node.rotation.set(...angles.map(degToRad))

  function update({ pose, step = standing }, seconds = 0) {
    const [x, y, z] = pose.hips
    hips.position.set(x, hipHeight + y - sink(step), z)
    turn(waist, pose.spine)
    turn(neck, pose.head)
    right(pose.armR, pose.handR)
    left(pose.armL, pose.handL)
    look(pose.lids)
    speak(pose.mouth)
    fan(pose.gills, seconds)
    wag(pose.tail)
    walk(step, pose.hips)
  }
  return { root, update, sits: true }
}
