/** What a recorded and a live person share: the desk in front, the look, and that the picture faces the audience. */
import { Group, MathUtils } from 'three'
import { body } from '../camera.mjs'
import { desk, reach } from './desk.mjs'
import { person } from './person.mjs'

const { degToRad, lerp, smoothstep } = MathUtils
const tall = 1.5
/** Seconds from one look to the other. */
const change = .8
const isHologram = ({ style }) => Number(style === 'hologram')

export function booth(movie, { hasDesk }) {
  const root = new Group(), front = new Group(), { mesh, place, draw } = person(movie)
  front.name = 'Front'
  front.add(mesh)
  if (hasDesk) front.add(desk())
  root.add(front)
  const wide = hasDesk ? reach : undefined
  root.userData.space = body({ x: 0, z: 0, reach: wide }, tall)

  /** A picture has only one side, so it does not turn with the figure. */
  function update({ step, calls: { look } }, time) {
    front.rotation.y = -degToRad(step.yaw)
    draw(lerp(isHologram(look.previous), isHologram(look.values), smoothstep(look.since, 0, change)), time)
  }
  return { root, mesh, place, update, height: tall, reach: wide }
}
