/** Turn complete states into pictures. The caller owns the clock, live or frame by frame. */
import {
  ACESFilmicToneMapping, Group, MathUtils, PCFShadowMap, PerspectiveCamera, WebGLRenderer,
} from 'three'
import { holder } from './addon/holder.mjs'
import { loader } from './addon/loader.mjs'
import { props } from './addon/props.mjs'
import { body, framing, usualHeight } from './camera.mjs'
import { figure } from './figure/figure.mjs'
import { performer } from './motion/performer.mjs'
import { room } from './room/room.mjs'

export function stage(canvas, report) {
  const renderer = new WebGLRenderer({ canvas, antialias: true })
  renderer.toneMapping = ACESFilmicToneMapping
  renderer.shadowMap.enabled = true
  renderer.shadowMap.type = PCFShadowMap
  const camera = new PerspectiveCamera()
  const addons = loader()
  const { create } = addons
  const mark = new Group()
  mark.name = 'Presenter'
  const actor = holder({ create, report, parent: mark, initial: figure() })
  const set = room(renderer, camera, mark, report)
  const scenery = holder({ create, report, parent: set.scene })
  const furniture = props(set.scene, { create, report })
  const acting = performer()
  const frame = framing(camera)

  let photo

  function resize(width, height, ratio = 1) {
    renderer.setPixelRatio(ratio)
    renderer.setSize(width, height, false)
  }

  function show(state, time) {
    photo = state.photo
    set.set(state.room, photo, time)
    acting.set(state.avatar, time)
    frame.set(state.camera, time)
    actor.use(state.figure.source)
    scenery.use(state.place.source)
    furniture.set(state.props, time)
  }

  function draw(time) {
    const { pose, step } = acting.at(time)
    actor.update({ pose, step }, time)
    mark.position.set(step.x, 0, step.z)
    mark.rotation.y = MathUtils.degToRad(step.yaw)
    scenery.update({}, time)
    furniture.draw(time)
    const { height = usualHeight } = actor.item
    const boxes = furniture.boxes()
    frame.place(mark.position, time, canvas.width / canvas.height, height, boxes, Boolean(photo))
    const shades = [body(mark.position, height), scenery.shade, ...boxes.map(({ box }) => box)]
    set.draw(time, shades.filter(shade => !shade.isEmpty()))
  }
  /** Wait until every requested add-on and photo is there or has failed. */
  const settled = () => Promise.all([addons.settled(), set.settled()])
  return { show, draw, resize, settled }
}
