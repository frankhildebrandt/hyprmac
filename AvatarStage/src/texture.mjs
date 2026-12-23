/** Load a picture as a colour texture that stays sharp at an angle. */
import { SRGBColorSpace, TextureLoader } from 'three'

export async function loadTexture(url) {
  const texture = await new TextureLoader().loadAsync(url)
  texture.colorSpace = SRGBColorSpace
  texture.anisotropy = 8
  return texture
}
