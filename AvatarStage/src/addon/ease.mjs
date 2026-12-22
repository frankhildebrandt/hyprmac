/** The value of one parameter on its way from the previous call to the last one. */
import { MathUtils } from 'three'

export const ease = ({ values, previous, since }, name, seconds) =>
  MathUtils.lerp(Number(previous[name]), Number(values[name]), MathUtils.smoothstep(since, 0, seconds))
