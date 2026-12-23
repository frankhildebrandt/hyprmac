/** Events on a line, or a plan with a row for every period. */
import { dayOf } from './dates.mjs'
import * as events from './events.mjs'
import { ratings } from './rating.mjs'
import * as schedule from './schedule.mjs'
import { blend, soft } from './style.mjs'

const states = ['open', 'active', 'done', 'failed'], fields = 2 + states.length
const lookOf = ({ timeline: { entries } }) => entries.some(entry => entry.to) ? schedule : events

/** The ends of a scale for these days, with a little room at both of them. */
function spanOf(days) {
  const low = Math.min(...days), high = Math.max(...days), room = Math.max(1, (high - low) * .02)
  return [low - room, high + room]
}

const middayOf = date => dayOf(date) + .5

/** Both ends and the state of every entry, and today. A single date ends with its day, month or year. */
export const values = ({ timeline: { entries, today } }) => [
  ...entries.flatMap(({ from, to, state }) => [dayOf(from), dayOf(to ?? from, true), ...states.map(name => Number(name === state))]),
  ...today ? [middayOf(today)] : [],
]
/** Everything appears at its place. Only later changes glide. */
export const origins = values

/** The days in a list of values: the ends of all entries, today and the scale. The scale follows the others, so that nothing leaves it on its way to another date. */
function daysOf(list, { timeline: { entries, today } }) {
  const [from, to] = [0, 1].map(k => entries.map((_, i) => list[i * fields + k])), midday = today && list[entries.length * fields]
  return { from, to, today: midday, span: spanOf([...from, ...to.filter((_, i) => entries[i].to), ...today ? [midday] : []]) }
}

export const areas = (context, card, box) => lookOf(card).areas(context, card, box, daysOf(values(card), card))

/** All days move at one pace. What follows from them glides from its visible state to the next one, too. */
export function paint(context, card, box, now, locale) {
  const colours = [soft, card.accent, ratings.good, ratings.bad]
  const looks = card.timeline.entries.map((_, i) => {
    const shares = states.map((_, k) => now.value(i * fields + 2 + k)), rest = Math.max(0, 1 - shares.reduce((sum, share) => sum + share, 0))
    return { colour: blend([[card.accent, rest], ...colours.map((colour, k) => [colour, shares[k]])]), openness: shares[0] }
  })
  const days = daysOf(values(card).map((_, k) => now.glide(list => list[k])), card), glide = (measure, mix) => now.glide(list => measure(daysOf(list, card)), 0, mix)
  lookOf(card).paint(context, card, box, now, { locale, days, glide, looks })
}
