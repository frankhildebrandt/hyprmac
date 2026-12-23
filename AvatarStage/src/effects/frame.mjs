/** The part of the room that the camera sees at the depth of the figure, so that an effect fills every framing. */
import { MathUtils, Vector2, Vector3 } from 'three'

export function frameOf(camera, { mark, height }) {
  const right = new Vector3(), up = new Vector3(), back = new Vector3()
  camera.updateMatrixWorld()
  camera.matrixWorld.extractBasis(right, up, back)
  const depth = new Vector3(mark.x, height / 2, mark.z).sub(camera.position).dot(back) * -1
  const half = depth * Math.tan(MathUtils.degToRad(camera.fov / 2))
  const middle = camera.position.clone().addScaledVector(back, -depth)
  return {
    middle: { value: middle }, right: { value: right }, up: { value: up }, back: { value: back },
    reach: { value: new Vector2(half * camera.aspect, half) },
  }
}

export const frame = `
  uniform vec3 middle, right, up, back;
  uniform vec2 reach;`
