/** Events on a line, or a plan with a row for every period. */
import { dayOf } from './dates.mjs'
import * as events from './events.mjs'
import { ratings } from './rating.mjs'
import * as schedule from './schedule.mjs'
import { blend, soft } from './style.mjs'

const states = ['open', 'active', 'done', 'failed'], fields = 2 + states.length
const lookOf = ({ timeline: { entries } }) => entries.some(entry => entry.to) ? schedule : events

/** The first and last day of everything on the card, with a little room at both ends. */
function spanOf({ entries, today }) {
  const days = entries.flatMap(({ from, to }) => [dayOf(from), dayOf(to ?? from, Boolean(to))])
  if (today) days.push(dayOf(today))
  const low = Math.min(...days), high = Math.max(...days), room = Math.max(1, (high - low) * .02)
  return [low - room, high + room]
}

/** Both ends and the state of every entry, the ends of the scale, and today. */
export const values = ({ timeline }) => [
  ...timeline.entries.flatMap(({ from, to, state }) => [dayOf(from), dayOf(to ?? from, Boolean(to)), ...states.map(name => Number(name === state))]),
  ...spanOf(timeline), ...timeline.today ? [dayOf(timeline.today) + .5] : [],
]
/** Everything appears at its place. Only later changes glide. */
export const origins = values

export const areas = (context, card, box) => lookOf(card).areas(context, card, box, spanOf(card.timeline))

export function paint(context, card, box, now, locale) {
  const { entries, today } = card.timeline, end = entries.length * fields
  const colours = [soft, card.accent, ratings.good, ratings.bad]
  lookOf(card).paint(context, card, box, now, {
    locale, goal: spanOf(card.timeline), low: now.value(end), high: now.value(end + 1), today: today && now.value(end + 2),
    periods: entries.map((_, i) => {
      const [from, to, ...shares] = Array.from({ length: fields }, (_, k) => now.value(i * fields + k))
      const rest = Math.max(0, 1 - shares.reduce((sum, share) => sum + share, 0))
      return { from, to, colour: blend([[card.accent, rest], ...colours.map((colour, k) => [colour, shares[k]])]), openness: shares[0] }
    }),
  })
}
