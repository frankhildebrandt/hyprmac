/** Load a picture as a colour texture. */
import { SRGBColorSpace, TextureLoader } from 'three'

export async function loadTexture(url) {
  const texture = await new TextureLoader().loadAsync(url)
  texture.colorSpace = SRGBColorSpace
  return texture
}
