/** Load a picture as a colour texture that stays sharp at an angle, or a movie that can play. */
import { SRGBColorSpace, TextureLoader } from 'three'
import { loadClip } from './movie/clip.mjs'

export async function loadTexture(url, fail) {
  if (url.endsWith('.clip')) return loadClip(url, fail)
  const texture = await new TextureLoader().loadAsync(url)
  texture.colorSpace = SRGBColorSpace
  texture.anisotropy = 8
  return texture
}
