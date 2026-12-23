/** Lamps that shine on the usual place of the figure go with it, so that it never leaves its light. Others stay with the room. */
const usualPlace = 1

export const accompany = (room, { x, z }) => ({
  ...room,
  spots: room.spots.map(spot => Math.hypot(spot.targetX, spot.targetZ) > usualPlace ? spot
    : { ...spot, x: spot.x + x, z: spot.z + z, targetX: spot.targetX + x, targetZ: spot.targetZ + z }),
})
