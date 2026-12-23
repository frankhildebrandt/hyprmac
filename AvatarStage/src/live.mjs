/**
 * A texture for a canvas that is painted again and again. WebKit replaces a whole sRGB picture three
 * times faster than it writes into an existing one. three.js takes that way only for videos, so the
 * texture passes as one. The graphics card still decodes its colours.
 */
import { CanvasTexture, NoColorSpace } from 'three'

class LiveTexture extends CanvasTexture {
  constructor(canvas) {
    super(canvas)
    this.isVideoTexture = true
    this.internalFormat = 'SRGB8_ALPHA8'
    this.colorSpace = NoColorSpace
  }

  /** A video would look for its next frame here. A canvas tells with needsUpdate when it has changed. */
  update() {}
}

/** An opaque canvas skips the way from its own premultiplied colours and back. */
export function liveTexture(canvas, { isOpaque = false } = {}) {
  const texture = new LiveTexture(canvas)
  texture.premultiplyAlpha = isOpaque
  return texture
}
