/** The sign of each kind of notice. It draws itself with one stroke. */
import { hologram } from '../cards/palette.mjs'

const signs = {
  info: [[[0, -.42], [0, -.4]], [[0, -.08], [0, .46]]],
  success: [[[-.44, .04], [-.12, .36], [.46, -.34]]],
  warning: [[[0, -.46], [0, .12]], [[0, .43], [0, .45]]],
  error: [[[-.34, -.34], [.34, .34]], [[.34, -.34], [-.34, .34]]],
  reminder: [[[0, -.42], [0, .04], [.32, .24]]],
  message: [[[-.3, .24], [-.48, .24], [-.48, -.36], [.48, -.36], [.48, .24], [-.02, .24], [-.3, .5], [-.3, .24]]],
}
const { good, warning, bad } = hologram.ratings
export const colours = { info: '#46d6ff', success: good, warning, error: bad, reminder: '#b79bff', message: '#ff9fce' }

const lengthOf = line => line.slice(1).reduce((sum, [x, y], i) => sum + Math.hypot(x - line[i][0], y - line[i][1]), 0)

/** progress runs from 0 to 1 over all lines of the sign. */
export function sign(context, kind, [x, y], radius, progress) {
  const lines = signs[kind], whole = lines.reduce((sum, line) => sum + lengthOf(line), 0)
  let rest = progress * whole
  Object.assign(context, { lineWidth: radius * .2, lineCap: 'round', lineJoin: 'round' })
  for (const line of lines) {
    if (rest <= 0) return
    context.setLineDash([Math.min(rest, 9) * radius, 99 * radius])
    context.beginPath()
    line.forEach(([px, py], i) => context[i ? 'lineTo' : 'moveTo'](x + px * radius, y + py * radius))
    context.stroke()
    rest -= lengthOf(line)
  }
  context.setLineDash([])
}
