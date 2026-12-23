/** Places for names beside points, so that no name covers a point or another name. */
const distance = 12

/** Right, left, above, below and the corners between them. */
const sides = [[1, 0], [-1, 0], [0, -1], [0, 1], [1, -1], [1, 1], [-1, -1], [-1, 1]]
/** Every side with and without room. The same place is always the same object. */
const [roomy, crowded] = [true, false].map(hasRoom => sides.map((_, side) => ({ side, hasRoom })))
const meet = (a, b) => a.left < b.right && b.left < a.right && a.top < b.bottom && b.top < a.bottom

/** The box of a name at one side of its point. */
export function beside({ x, y, radius }, { width, height }, side) {
  const [across, down] = sides[side], reach = across && down ? radius * Math.SQRT1_2 : radius
  const left = x - width / 2 + across * (reach + distance + width / 2), top = y - height / 2 + down * (reach + height / 2)
  return { left, right: left + width, top, bottom: top + height }
}

/** The side of every name, and whether there is room for it. The first names choose first. */
export function placed(points, sizes, box) {
  const taken = points.map(({ x, y, radius }) => ({ left: x - radius, right: x + radius, top: y - radius, bottom: y + radius }))
  const isInside = ({ left, right, top, bottom }) => left >= box.left && right <= box.right && top >= box.top && bottom <= box.bottom
  return points.map((point, i) => {
    const areas = sides.map((_, side) => beside(point, sizes[i], side))
    const free = areas.findIndex(area => isInside(area) && !taken.some(other => meet(area, other)))
    if (free < 0) return crowded[Math.max(0, areas.findIndex(isInside))]
    taken.push(areas[free])
    return roomy[free]
  })
}
