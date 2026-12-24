/**
 * Places in a row that keep their distance and stay as close to their wishes as possible. A size is the
 * room around a place. Places that touch move as one group.
 */
const mean = list => list.reduce((sum, value) => sum + value, 0) / list.length

export function separate(row, low = -Infinity, high = Infinity) {
  const offsets = []
  row.forEach(({ size }, i) => offsets.push(i ? offsets[i - 1] + (row[i - 1].size + size) / 2 : 0))
  const groups = []
  row.forEach(({ wish }, i) => {
    let group = [wish - offsets[i]]
    while (groups.length && mean(groups.at(-1)) > mean(group)) group = [...groups.pop(), ...group]
    groups.push(group)
  })
  const starts = groups.flatMap(group => group.map(() => mean(group)))
  const least = low + (row[0]?.size ?? 0) / 2, most = high - (row.at(-1)?.size ?? 0) / 2 - (offsets.at(-1) ?? 0)
  return starts.map((start, i) => Math.min(most, Math.max(least, start)) + offsets[i])
}
