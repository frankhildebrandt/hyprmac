/** Turn complete states into pictures. The caller owns the clock, live or frame by frame. */
import { ACESFilmicToneMapping, MathUtils, PCFShadowMap, PerspectiveCamera, WebGLRenderer } from 'three'
import { framing } from './camera.mjs'
import { figure } from './figure/figure.mjs'
import { performer } from './motion/performer.mjs'
import { room } from './room/room.mjs'

export function stage(canvas) {
  const renderer = new WebGLRenderer({ canvas, antialias: true })
  renderer.toneMapping = ACESFilmicToneMapping
  renderer.shadowMap.enabled = true
  renderer.shadowMap.type = PCFShadowMap
  const camera = new PerspectiveCamera()
  const actor = figure()
  const set = room(renderer, camera, actor.root)
  const acting = performer()
  const frame = framing(camera)

  function resize(width, height, ratio = 1) {
    renderer.setPixelRatio(ratio)
    renderer.setSize(width, height, false)
  }

  function show({ room: next, avatar, camera: shot }, time) {
    set.set(next, time)
    acting.set(avatar, time)
    frame.set(shot, time)
  }

  function draw(time) {
    const { pose, step } = acting.at(time)
    actor.apply(pose, time, step)
    actor.root.position.set(step.x, 0, step.z)
    actor.root.rotation.y = MathUtils.degToRad(step.yaw)
    frame.place(actor.root.position, time, canvas.width / canvas.height)
    set.draw(time)
  }
  return { show, draw, resize }
}
