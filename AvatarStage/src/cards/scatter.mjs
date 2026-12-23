/** Points between two axes, for what belongs together and what stands out. A third number is the area of a point. */
import { MathUtils } from 'three'
import { turning } from './axis.mjs'
import { beside, placed } from './labels.mjs'
import { scaleOf, spanOf } from './scale.mjs'
import { apart, glowing, ink, soft } from './style.mjs'
import { fit, heightOf, rise, widthOf } from './text.mjs'

/** The room for the marks and names of the axes, and for the largest point at the edge. */
const left = 150, head = 62, foot = 108, inset = 62
const usual = 15, largest = 58, smallest = 9
/** From here on, numbers are written short, such as 12 Mio. */
const long = 1e7
const halo = '#0a1a27', type = { size: 30, weight: 500 }, heading = { size: 36, least: 22, weight: 500 }

export const values = ({ chart }) => chart.values.flatMap(entry => entry.values)
/** The points are at their place from the beginning and only appear one after the other. */
export const origins = values

/** Years have no separator, larger numbers do. */
const written = (value, locale, digits) => value.toLocaleString(locale, Math.abs(value) >= long ? { notation: 'compact', maximumFractionDigits: 2 }
  : { minimumFractionDigits: digits, maximumFractionDigits: digits ?? 12, useGrouping: 'min2' })

/** As many decimals as the numbers need, but not many more than their distances. */
function digitsOf(numbers) {
  const most = MathUtils.clamp(2 - Math.floor(Math.log10(spanOf(numbers) || 1)), 2, 12)
  for (let digits = 0; digits < most; digits++) if (numbers.every(number => Number(number.toFixed(digits)) === number)) return digits
  return most
}

/** Equal values have no distance. Then the other ones set the scale, so that the points glide apart and together. */
function spanBetween(former, next, share) {
  const [from, to] = [former, next].map(spanOf)
  return MathUtils.lerp(from || to, to || from, share)
}

/** The scales and points for one set of numbers. value gives the k-th number of the i-th entry. A low box has less room at its edges. */
function layout({ chart: { values: list, series } }, box, value, spans = []) {
  const plot = { left: box.x + left, right: box.x + box.width, top: box.y + head, bottom: box.y + box.height - foot }
  const [across, up, areas] = series.map((_, k) => list.map((_, i) => value(i, k))), most = Math.max(1e-9, ...areas ?? [])
  const edge = Math.min(inset, (plot.bottom - plot.top) * .2), widest = Math.min(largest, edge - 4)
  const x = scaleOf(across, plot.left + inset, plot.right - inset, 190, { margin: inset, span: spans[0] }), y = scaleOf(up, plot.bottom - edge, plot.top + edge, 58, { margin: edge, span: spans[1] })
  const radius = i => areas ? Math.max(smallest, widest * Math.sqrt(Math.max(0, areas[i]) / most)) : usual
  const names = { ...plot, left: plot.left + 10 }
  return { plot, names, x, y, points: list.map((_, i) => ({ x: x.at(across[i]), y: y.at(up[i]), radius: radius(i) })) }
}

const goalOf = ({ chart }) => (i, k) => chart.values[i].values[k]

/** Many points have smaller names. */
function labels(context, { chart: { values: list } }) {
  const limits = { width: 380, size: list.length > 12 ? 30 : 36, least: 22, weight: 600 }
  return list.map(({ label }) => {
    const text = fit(context, label || ' ', limits)
    return { ...text, width: widthOf(context, text), height: heightOf(text) }
  })
}

export function areas(context, card, box) {
  const { names, points } = layout(card, box, goalOf(card)), texts = labels(context, card), places = placed(points, texts, names)
  return points.map((point, i) => {
    const name = beside(point, texts[i], places[i].side), reach = point.radius + 12
    const [from, to] = [Math.min(name.left - 10, point.x - reach), Math.max(name.right + 10, point.x + reach)], [top, bottom] = [Math.min(name.top, point.y - reach), Math.max(name.bottom, point.y + reach)]
    return { x: from, y: top, width: to - from, height: bottom - top }
  })
}

/** A thin line across the plot with its number at the axis. */
function mark(context, { plot, isUpright, place, text, colour, line, progress, opacity }) {
  apart(context, () => {
    context.globalAlpha = progress * opacity
    context.fillStyle = line
    if (isUpright) context.fillRect(place - 1, plot.top, 2, plot.bottom - plot.top)
    else context.fillRect(plot.left, place - 1, plot.right - plot.left, 2)
  })
  const words = fit(context, text, { ...type, width: left - 24, least: 18 })
  rise(context, words, { ...isUpright ? { x: place, y: plot.bottom + 12, align: 'center' } : { x: plot.left - 16, y: place - heightOf(words) / 2, align: 'right' }, colour, progress, opacity })
}

/** The round marks make room for the numbers of the chosen point. */
function marks(context, { plot, points, ...scales }, now, locale) {
  for (const key of ['x', 'y']) for (const { value, place, share } of scales[key].marks()) {
    const room = key === 'x' ? 140 : 44, hidden = points.reduce((sum, point, i) => sum + (Math.abs(point[key] - place) < room ? now.chosen(i) : 0), 0)
    mark(context, { plot, isUpright: key === 'x', place, text: written(value, locale), colour: soft, line: '#9db4c62e', progress: now.enter(2), opacity: share * Math.max(0, 1 - hidden) })
  }
}

/** What the axes and the size of a point mean. */
function legend(context, { chart: { series: [across, up, area] } }, { plot }, now) {
  const progress = now.enter(2), wide = (plot.right - left) / 2, name = (text, place) => rise(context, text, { ...place, colour: soft, progress })
  name(fit(context, `↑ ${up}`, { ...heading, width: wide }), { x: plot.left - 16, y: plot.top - head })
  name(fit(context, `${across} →`, { ...heading, width: wide }), { x: plot.right, y: plot.bottom + 56, align: 'right' })
  if (!area) return
  const text = fit(context, area, { ...heading, width: wide * .7 }), x = plot.right - widthOf(context, text) - 34, y = plot.top - head + heightOf(text) / 2
  name(text, { x: plot.right, y: plot.top - head, align: 'right' })
  apart(context, () => {
    Object.assign(context, { globalAlpha: progress, strokeStyle: soft, lineWidth: 3 })
    for (const [place, radius] of [[x, 15], [x - 34, 7]]) {
      context.beginPath()
      context.arc(place, y, radius, 0, 7)
      context.stroke()
    }
  })
}

function drop(context, { x, y, radius }, colour, arrival, light) {
  apart(context, () => {
    context.globalAlpha = Math.min(1, arrival * 2) * light
    glowing(context, colour, 22, faint => {
      Object.assign(context, { fillStyle: faint(colour, .5), strokeStyle: faint(colour), lineWidth: 4 })
      context.beginPath()
      context.arc(x, y, radius * arrival, 0, 7)
      context.fill()
      context.stroke()
    })
  })
}

export function paint(context, card, box, now, locale) {
  const { chart: { values: list, series }, accent } = card, many = series.length, goal = goalOf(card)
  const before = (i, k) => now.former(i * many + k) ?? goal(i, k), numbers = [before, goal].map(value => [0, 1].map(k => list.map((_, i) => value(i, k))))
  const spans = [0, 1].map(k => spanBetween(numbers[0][k], numbers[1][k], now.settled(0)))
  const drawn = layout(card, box, (i, k) => now.value(i * many + k), spans), { points, plot, names } = drawn, texts = labels(context, card)
  const [former, next] = [before, goal].map(value => placed(layout(card, box, value).points, texts, names))
  const digits = numbers[1].map(digitsOf)
  marks(context, drawn, now, locale)
  legend(context, card, drawn, now)
  points.forEach((point, i) => {
    const colour = accent, line = accent + '99', opacity = now.chosen(i), progress = now.arrival(i)
    if (!opacity) return
    mark(context, { plot, isUpright: true, place: point.x, text: written(now.value(i * many), locale, digits[0]), colour, line, progress, opacity })
    mark(context, { plot, isUpright: false, place: point.y, text: written(now.value(i * many + 1), locale, digits[1]), colour, line, progress, opacity })
  })
  /** Small points lie on top of large ones. */
  points.map((_, i) => i).sort((a, b) => (goal(b, 2) ?? 0) - (goal(a, 2) ?? 0)).forEach(i => {
    if (now.arrival(i)) drop(context, points[i], accent, now.arrival(i), now.light(i))
  })
  texts.forEach((text, i) => {
    const { side: { side, hasRoom }, opacity } = turning(former[i], next[i], now.settled(i * many + many - 1)), { left: x, top: y } = beside(points[i], text, side)
    rise(context, text, { x, y, colour: ink, progress: now.arrival(i), opacity: now.light(i) * opacity * Math.max(hasRoom, now.chosen(i)), halo })
  })
}
