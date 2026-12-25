/** A figure made of the live camera picture of a person, who sits behind a desk. */
import { feed } from '../movie/feed.mjs'
import { screen } from '../movie/screen.mjs'
import { booth } from './booth.mjs'
import { outlineOf, usual } from './outline.mjs'
import { stand } from './stand.mjs'

/** The size of every picture that BetterCam sends, with the opacity in its lower half. */
const width = 1920, height = 2160, aspect = 2 * width / height
const matteWidth = 96, matteHeight = matteWidth / aspect
/** The head is where it is in most of so many looks, with this number of pictures from one to the next. */
const looks = 5, distance = 6
/** Milliseconds without a new picture before the person leaves, so nobody stays frozen when the camera stops. */
const patience = 1000

/** Reads how opaque the person is in the picture that the canvas shows. */
function reader(canvas) {
  const small = Object.assign(document.createElement('canvas'), { width: matteWidth, height: matteHeight })
  const context = small.getContext('2d', { willReadFrequently: true })
  return () => {
    context.drawImage(canvas, 0, height / 2, width, height / 2, 0, 0, matteWidth, matteHeight)
    const { data } = context.getImageData(0, 0, matteWidth, matteHeight)
    return { width: matteWidth, values: data.filter((_, i) => i % 4 === 0) }
  }
}

const live = () => {
  const { canvas, texture, paint } = screen(width, height)
  return { texture, paint, matte: reader(canvas) }
}

/** Nobody appears before the head has been found, so the person never jumps into place. */
export function presence(url, { texture, paint, matte } = live(), watch = feed, now = () => performance.now()) {
  const { mesh, place, update, ...figure } = booth(texture, { hasDesk: true })
  let seen = [], isPlaced = false, isSearching = true, count = 0, since = Infinity, shown = -Infinity
  mesh.visible = false

  function search() {
    const outline = outlineOf(matte())
    if (outline) seen.push(outline)
    if (seen.length < looks) return
    place(stand({ ...usual(seen), bottom: 1, hasDesk: true, aspect }))
    seen = []
    isPlaced = true
    isSearching = false
  }

  function show(frame) {
    paint(frame)
    if (isSearching && count++ % distance === 0) search()
    shown = now()
  }

  texture.addEventListener('dispose', watch(url, show))

  return {
    ...figure,
    update(input, time) {
      const { align } = input.calls
      if (align.since < since) isSearching = true
      since = align.since
      mesh.visible = isPlaced && now() - shown < patience
      update(input, time)
    },
  }
}
