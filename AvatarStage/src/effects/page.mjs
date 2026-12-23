/** The part of the picture that the display covers. Everything that flies in front of it turns faint, so that the slide can still be read. */
import { corners } from '../camera.mjs'

/** Left, bottom, right and top from -1 to 1. Without a display nothing lies between them. */
export function pageOf(box, camera) {
  if (box.isEmpty()) return [1, 1, -1, -1]
  const seen = corners(box).map(corner => corner.project(camera))
  const [x, y] = ['x', 'y'].map(axis => seen.map(point => point[axis]))
  return [Math.min(...x), Math.min(...y), Math.max(...x), Math.max(...y)]
}

/** The visible share of something at a place of the picture. */
export const overPage = `
  uniform vec4 page;
  float beside(vec2 place) {
    vec2 inside = smoothstep(vec2(0.), vec2(.05), min(place - page.xy, page.zw - place));
    return mix(1., .2, inside.x * inside.y);
  }`
