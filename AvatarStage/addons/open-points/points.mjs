/** Read the written list and tell where every point is at one moment after a call. */
export const limit = 6

const check = /[✓✔✅]\uFE0F?/gu
const numbered = /^(\d{1,3})(?:[.:)]|(?=\s|$))\s*(.*)$/u

/** A line without a number gets its place in the list. The same number twice stays two points. */
function read(entries) {
  const points = new Map()
  entries.split('\n').map(line => line.trim()).filter(Boolean).forEach((line, i) => {
    const words = line.replace(check, ' ').replace(/\s+/g, ' ').trim()
    const [, number = String(i + 1), text = words] = words.match(numbered) ?? []
    let key = number
    while (points.has(key)) key += '+'
    points.set(key, { key, number, text, isDone: line.search(check) >= 0 })
  })
  return points
}

/** The open points from top to bottom. Those without a place end in a count. */
function placed(points) {
  const open = [...points.values()].filter(({ isDone }) => !isDone)
  if (open.length <= limit) return open
  const rest = open.length - limit + 1
  return [...open.slice(0, limit - 1), { key: 'rest', number: '+' + rest, text: '' }]
}

/** Every point that was or will be visible. Place is its line counted from the middle of the list. */
export function changes(before, after) {
  const known = read(after), rows = new Map()
  const last = placed(read(before)), next = placed(known)
  const place = (i, list) => i - (list.length - 1) / 2
  last.forEach((point, i) => rows.set(point.key, { ...point, from: place(i, last) }))
  next.forEach((point, i) => rows.set(point.key, { ...rows.get(point.key), ...point, to: place(i, next) }))
  for (const row of rows.values()) row.isDecided = row.to === undefined && Boolean(known.get(row.key)?.isDone)
  return { rows: [...rows.values()], before: last.length, after: next.length }
}
