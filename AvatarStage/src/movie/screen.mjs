/** A canvas that shows one picture of a movie after the other, and its texture. */
import { liveTexture } from '../live.mjs'

export function screen(width, height) {
  const canvas = Object.assign(document.createElement('canvas'), { width, height }), context = canvas.getContext('2d')
  const texture = liveTexture(canvas, { isOpaque: true })
  texture.generateMipmaps = false
  texture.minFilter = texture.magFilter

  function paint(frame) {
    context.drawImage(frame, 0, 0, width, height)
    texture.needsUpdate = true
  }
  return { canvas, texture, paint }
}
