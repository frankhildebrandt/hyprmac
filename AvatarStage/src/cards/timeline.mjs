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

/** The scale as it is when nothing moves. */
const goalOf = ({ entries, today }) =>
  spanOf([...entries.flatMap(({ from, to }) => [dayOf(from), dayOf(to ?? from, Boolean(to))]), ...today ? [middayOf(today)] : []])

/** Both ends and the state of every entry, and today. */
export const values = ({ timeline: { entries, today } }) => [
  ...entries.flatMap(({ from, to, state }) => [dayOf(from), dayOf(to ?? from, Boolean(to)), ...states.map(name => Number(name === state))]),
  ...today ? [middayOf(today)] : [],
]
/** Everything appears at its place. Only later changes glide. */
export const origins = values

export const areas = (context, card, box) => lookOf(card).areas(context, card, box, goalOf(card.timeline))

/** The scale follows the days that are visible, so that nothing leaves it on its way to another date. */
export function paint(context, card, box, now, locale) {
  const { entries } = card.timeline, colours = [soft, card.accent, ratings.good, ratings.bad]
  const today = card.timeline.today && now.value(entries.length * fields)
  const periods = entries.map((_, i) => {
    const [from, to, ...shares] = Array.from({ length: fields }, (_, k) => now.value(i * fields + k))
    const rest = Math.max(0, 1 - shares.reduce((sum, share) => sum + share, 0))
    return { former: now.former(i * fields), goal: dayOf(entries[i].from), from, to, colour: blend([[card.accent, rest], ...colours.map((colour, k) => [colour, shares[k]])]), openness: shares[0] }
  })
  const span = spanOf([...periods.flatMap(({ from, to }) => [from, to]), ...today ? [today] : []])
  lookOf(card).paint(context, card, box, now, { locale, goal: goalOf(card.timeline), span, today, periods })
}
