/** Load a picture as a colour texture that stays sharp at an angle, or a movie that can play. Both are complete when they arrive. */
import { SRGBColorSpace, TextureLoader } from 'three'
import { loadClip } from './movie/clip.mjs'

/** The loudness of a song. It arrives like a picture, but only a card can draw it. */
async function loadWave(url) {
  const response = await fetch(url)
  if (!response.ok) throw new Error('Cannot load the song')
  return { image: await response.json(), dispose() {} }
}

export async function loadTexture(url, fail) {
  if (url.endsWith('.clip')) return loadClip(url, fail)
  if (url.endsWith('.wave')) return loadWave(url)
  const texture = await new TextureLoader().loadAsync(url)
  await texture.image.decode()
  texture.colorSpace = SRGBColorSpace
  texture.anisotropy = 8
  return texture
}

/** The picture is also on the graphics card, so that no change has to wait for it. */
export const uploading = (renderer, load = loadTexture) => async (url, fail) => {
  const texture = await load(url, fail)
  if (texture.isTexture) renderer.initTexture(texture)
  return texture
}
