/** Green light that rises from a line while it dissolves. */
const count = 60, seconds = 1.1, spread = [1, .16, .06]

/** An even scatter that is the same in every picture. */
const scatter = (i, seed) => {
  const wave = Math.sin(i * 12.9898 + seed * 78.233) * 43758.5453
  return wave - Math.floor(wave)
}

export function sparks(THREE, line) {
  const seeds = Array.from({ length: count }, (_, i) => [0, 1, 2, 3].map(seed => scatter(i + 1, seed + 4 * line)))
  const positions = new THREE.BufferAttribute(new Float32Array(3 * count), 3)
  const shape = new THREE.BufferGeometry().setAttribute('position', positions)
  const glow = new THREE.PointsMaterial({
    color: '#8dffc0', size: .026, transparent: true, depthWrite: false, toneMapped: false, fog: false,
  })
  const points = new THREE.Points(shape, glow)
  points.name = 'Sparks'
  points.renderOrder = 3
  points.frustumCulled = false

  function draw(since) {
    points.visible = since > 0 && since < seconds
    if (!points.visible) return
    const t = since / seconds
    seeds.forEach(([x, y, z, speed], i) => positions.setXYZ(i, (x - .5) * spread[0],
      (y - .5) * spread[1] + (.08 + .3 * speed) * t, (z - .5) * spread[2] + .02))
    positions.needsUpdate = true
    glow.opacity = Math.min(1, 8 * t) * (1 - t * t)
  }
  draw(-1)
  return { points, draw }
}
