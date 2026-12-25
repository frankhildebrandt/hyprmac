/** Turn complete states into pictures. The caller owns the clock, live or frame by frame. */
import {
  ACESFilmicToneMapping, Group, MathUtils, PCFShadowMap, PerspectiveCamera, Vector3, WebGLRenderer,
} from 'three'
import { beam } from './addon/beam.mjs'
import { blame } from './addon/blame.mjs'
import { free } from './addon/free.mjs'
import { holder } from './addon/holder.mjs'
import { loader } from './addon/loader.mjs'
import { props } from './addon/props.mjs'
import { roomItem } from './addon/room-item.mjs'
import { sizeOf } from './addon/size.mjs'
import { venue } from './addon/venue.mjs'
import { warmer } from './addon/warm.mjs'
import { across, body, framing, sight, surroundings, usualHeight } from './camera.mjs'
import { display } from './display/display.mjs'
import { effects } from './effects/effects.mjs'
import { figure } from './figure/figure.mjs'
import { follow } from './follow.mjs'
import { aimOf, attend, yielding } from './motion/attend.mjs'
import { facing, towardsAudience } from './motion/facing.mjs'
import { isClear } from './motion/paths.mjs'
import { hasTime } from './motion/pastime.mjs'
import { performer } from './motion/performer.mjs'
import { notices } from './notices/notices.mjs'
import { accompany } from './room/accompany.mjs'
import { room } from './room/room.mjs'
import { seat } from './room/seat.mjs'
import { footing, subtitle } from './speech/subtitle.mjs'
import { uploading } from './texture.mjs'

/** The camera returns so slowly after the last words that it hardly moves in the pause between two slides. */
const settling = 4

/** measured receives the source and the size of every add-on before it appears, so that a prop can still get a free spot. */
export function stage(canvas, report, measured) {
  const renderer = new WebGLRenderer({ canvas, antialias: true })
  renderer.toneMapping = ACESFilmicToneMapping
  renderer.shadowMap.enabled = true
  renderer.shadowMap.type = PCFShadowMap
  const camera = new PerspectiveCamera()
  const mark = new Group()
  mark.name = 'Presenter'
  const set = room(renderer, camera, mark, report)
  const warm = warmer(renderer, set.scene, camera)
  const addons = loader(undefined, prepare), { create } = addons
  const light = beam(mark), actor = holder({ create, report, parent: light.body, light, initial: figure() })
  const place = venue(set.scene, set.wall)
  const createRoom = async source => roomItem(await create(source, place.body), source, report)
  const scenery = holder({ create: createRoom, report, parent: place.body, light: place, onDrop: room => room.release() })
  const furniture = props(set.actors, { create, report })
  const screen = display(set.presentation, report, uploading(renderer))
  const news = notices(set.presentation)
  const captions = subtitle(set.presentation), cube = seat(set.actors)
  const acting = performer(), special = effects(set.particles)
  const frame = framing(camera), tall = follow(usualHeight, .8), speaking = follow(0, .9)

  let photo, isAuto, isCropped, limit, home, idle, resident
  prepareStage()

  function prepare(root, predecessor, source) {
    const size = sizeOf(root)
    if (size) measured(source, size)
    return warm(root, predecessor)
  }

  /** The figure and everything that belongs to the stage. */
  function prepareStage() {
    return warm(new Group())
  }

  function resize(width, height, ratio = 1) {
    renderer.setPixelRatio(ratio)
    renderer.setSize(width, height, false)
  }

  function show(state, time) {
    photo = state.photo
    isAuto = state.camera === 'auto'
    isCropped = !isAuto && state.camera !== 'wide'
    limit = state.place.space?.cameraDistance
    set.set(state.room, photo)
    home = state.avatar
    set.wall.stand(home, time)
    acting.set(state.avatar, time, state.speech)
    speaking.go(state.speech && state.speech.subtitles !== false ? 1 : 0, time, state.speech ? .9 : settling)
    frame.set(state.camera, time, limit)
    frame.ride(Boolean(state.deck), time)
    actor.set(state.figure, time)
    idle = hasTime(state) ? state : undefined
    if (idle) rest(time)
    scenery.set(state.place, time)
    furniture.set(state.props, time)
    screen.set(state.display, state.deck, state.timer, time)
    news.set(state.notices ?? [], time)
    if (special.set(state.effect, time) === 'beam') actor.again()
  }

  /** Without work every figure follows its own pastime. */
  function rest(time) {
    resident = actor.item
    acting.roam(ground(idle), time)
  }

  /** What a figure without work likes to do and where it may walk. A narrow window shows less of the stage. */
  const ground = ({ place }) => ({
    pastime: actor.item.pastime,
    space: place.space,
    get width() { return wandering() },
    isClear: (from, to) => isClear(from, to, furniture.boxes().map(({ box }) => box)),
  })
  const wandering = () => MathUtils.clamp(.75 * canvas.width / canvas.height, .4, 1.1)

  /** What the figure attends to from its own point of view. */
  function attention(busy, { stride }, mirroring) {
    const aim = aimOf(screen.attention, news.attention)
    return aim && yielding(fromMark(aim), busy, stride, mirroring)
  }

  /** The goal from the point of view of the figure. */
  function fromMark(aim) {
    mark.updateMatrixWorld()
    return aim && { ...aim, goal: mark.worldToLocal(aim.goal.clone()) }
  }

  /** The whole figure turns to the display. The pose continues with what is left of the way. */
  function present(walked, { pose, busy, mirroring }, height) {
    const step = facing(fromMark(screen.attention), walked, busy)
    mark.rotation.y = MathUtils.degToRad(step.yaw)
    const aim = attention(busy, walked, mirroring)
    return { step, pose: attend(towardsAudience(pose, step.yaw - walked.yaw, aim?.look ?? 0), aim, height) }
  }

  /** Keep spoken words clear of the projector, and of the figure in a narrow window. */
  function covered(time, aspect) {
    const isBelow = isAuto && (aspect < 1 || !screen.space.isEmpty())
    return { ...news.covered(time, aspect), bottom: isBelow ? speaking.at(time) * footing(aspect) : 0 }
  }

  function paint(time) {
    actor.advance(time)
    if (idle && resident !== actor.item) rest(time)
    const { height = usualHeight } = actor.item, aspect = canvas.width / canvas.height
    const act = acting.at(time, news.feeling(time)), { step, words } = act
    mark.position.set(step.x, 0, step.z)
    mark.rotation.y = MathUtils.degToRad(step.yaw)
    if (!scenery.isLoading) set.change(time, scenery.isLeaving && !place.isLeaving ? place.body : undefined)
    scenery.advance(time)
    scenery.update(scenery.calls(time), time)
    /** The display does not follow a figure that is still on its way back to it. */
    const anchor = step.isRoaming ? new Vector3(home.x, 0, home.z) : mark.position
    screen.draw(time, anchor, { height, reach: actor.item.reach },
      { aspect, sight: limit && sight(limit, aspect), isCropped, room: scenery.space, projector: scenery.item?.projector })
    furniture.draw(time)
    const boxes = furniture.boxes(), { reach } = actor.item, own = body({ ...step, reach }, height)
    const seen = [...boxes, ...screen.boxes()]
    tall.go(height, time)
    const around = step.isRoaming ? [{ id: 'way', box: surroundings(home, wandering(), height) }] : []
    frame.place({ ...(step.isRoaming ? home : step), reach }, time, aspect, tall.at(time), [...seen, ...around], Boolean(photo), covered(time, aspect))
    cube.draw(step.seat, time)
    news.draw(time, camera, screen.side === 'right' ? 'left' : 'right', isAuto && seen.length > 0)
    captions.draw(words?.isCaptioned ? words : undefined, camera, across(own, camera), time)
    actor.update({ ...present(step, act, height), calls: actor.calls(time) }, time)
    const shades = [own, scenery.shade, ...boxes.map(({ box }) => box)]
    const subject = { mark: mark.position, height }
    special.draw(time, camera, subject, canvas.height, screen.space)
    const render = () => set.draw(time, shades.filter(shade => !shade.isEmpty()), {
      display: screen.foreground, litDisplay: screen.hasHousing, venue: place.body,
      pulse: special.pulse(time), ripple: news.ripple(time), light: room => special.light(accompany(room, mark.position), time, subject),
    })
    screen.render(render)
  }

  /** One add-on that cannot be drawn does not take the others along. */
  function draw(time) {
    try {
      paint(time)
    } catch (error) {
      blame([actor, scenery, ...furniture.places()], () => paint(time), error)
    }
  }

  /** Wait until every requested add-on and picture is there or has failed. The answer tells whether a movie needs another picture. */
  const settled = async () => (await Promise.all([addons.settled(), set.settled(), screen.settled(), actor.item.settled?.()])).some(Boolean)

  /** The movies on the stage do not move on with its time. */
  function postpone(seconds) {
    for (const place of [set, screen]) place.postpone(seconds)
    actor.item.postpone?.(seconds)
  }

  /** Build an add-on before it is needed and tell its size. */
  async function measure(source) {
    const { root } = await addons.create(source), size = sizeOf(root)
    free(root)
    return size
  }
  return { show, hear: acting.hear, follow: acting.follow, draw, resize, settled, postpone, measure }
}
