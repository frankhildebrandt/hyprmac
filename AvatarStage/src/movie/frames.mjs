/**
 * A texture that takes decoded pictures straight from the graphics card. The way over a canvas costs WebKit 18 ms for
 * every live picture. The shader has to decode the colours, because WebKit ignores sRGB formats on this way.
 */
import { SRGBColorSpace, VideoFrameTexture } from 'three'

export function frames(width, height) {
  const texture = new VideoFrameTexture()
  texture.colorSpace = SRGBColorSpace
  texture.image = { width, height }
  let last

  /** Whoever has decoded the frame closes it, but the texture may need it later. */
  function paint(frame) {
    last?.close()
    last = frame.clone()
    texture.setFrame(last)
  }
  texture.addEventListener('dispose', () => last?.close())
  return { texture, paint }
}
