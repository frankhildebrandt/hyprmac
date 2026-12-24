/** One glowing bar that fades towards its lower end. */
import { glowing } from './style.mjs'

export function bar(context, { x, y, width, height, colour, corners }) {
  glowing(context, colour, 18, faint => {
    const paintwork = context.createLinearGradient(0, y, 0, y + height)
    paintwork.addColorStop(0, faint(colour))
    paintwork.addColorStop(1, faint(colour + '88'))
    context.fillStyle = paintwork
    context.beginPath()
    context.roundRect(x, y, width, height, corners)
    context.fill()
  })
}
