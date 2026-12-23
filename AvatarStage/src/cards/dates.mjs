/** Dates such as 2026, 2026-03 or 2026-03-14, counted in days. */
const length = 864e5
const partsOf = date => date.split('-').map(Number)
const count = (year, month = 0, day = 1) => Date.UTC(year, month, day) / length

/** The first day of a date, or the day after its last one. */
export function dayOf(date, isEnd = false) {
  const [year, month, day] = partsOf(date), after = Number(isEnd)
  if (day) return count(year, month - 1, day + after)
  return month ? count(year, month - 1 + after) : count(year + after)
}

const write = (day, locale, options) => new Date(day * length).toLocaleDateString(locale, { timeZone: 'UTC', ...options })

/** As exact as the date itself. */
export function nameOf(date, locale, month = 'long') {
  const [, hasMonth, hasDay] = partsOf(date)
  return write(dayOf(date), locale, { year: 'numeric', ...hasMonth && { month }, ...hasDay && { day: 'numeric' } })
}

/** The word for the current day. */
export const today = locale => new Intl.RelativeTimeFormat(locale, { numeric: 'auto' }).format(0, 'day')

/** The steps of a scale from days to a thousand years. first is the last step at or before a day, next the one after it. */
const steps = [
  ...[1, 2].map(days => ({ first: day => Math.floor(day), next: day => day + days, options: { day: 'numeric', month: 'short' } })),
  ...[1, 2].map(weeks => ({ first: day => Math.floor((day + 3) / 7) * 7 - 3, next: day => day + 7 * weeks, options: { day: 'numeric', month: 'short' } })),
  ...[1, 3].map(months => ({
    first: day => { const date = new Date(day * length); return count(date.getUTCFullYear(), Math.floor(date.getUTCMonth() / months) * months) },
    next: day => { const date = new Date(day * length); return count(date.getUTCFullYear(), date.getUTCMonth() + months) },
    options: { month: 'short' }, isPart: true,
  })),
  ...[1, 2, 5, 10, 20, 50, 100, 200, 500, 1000].map(years => ({
    first: day => count(Math.floor(new Date(day * length).getUTCFullYear() / years) * years),
    next: day => count(new Date(day * length).getUTCFullYear() + years),
    options: { year: 'numeric' },
  })),
]

/** Up to most round dates between two days. A January also names its year. */
export function ticks(low, high, most, locale) {
  for (const { first, next, options, isPart } of steps) {
    const days = []
    for (let day = first(low); day <= high && days.length <= most + 1; day = next(day)) if (day >= low) days.push(day)
    if (days.length > most) continue
    const needsYear = (day, i) => isPart && (new Date(day * length).getUTCMonth() === 0 || !i && high - low > 366)
    return days.map((day, i) => ({ day, text: write(day, locale, needsYear(day, i) ? { ...options, year: 'numeric' } : options) }))
  }
  return []
}
