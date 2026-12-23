const capacity = 12, radius = .55, height = .95, orbit = .33
const navy = '#26375f'
const colors = ['#ff6f61', '#f6d365', '#62c5c6', navy]

/** When the palette would wrap to the first colour at the seam, skip it. */
const color = (i, count) => i === count - 1 && i % colors.length === 0 ? '#b7a3ff' : colors[i % colors.length]

/** Each field reads one row of the same texture. */
function lettering(THREE) {
  const canvas = document.createElement('canvas'), row = 160
  canvas.width = 2 * row
  canvas.height = capacity * row
  const pen = canvas.getContext('2d')
  const map = new THREE.CanvasTexture(canvas)
  map.colorSpace = THREE.SRGBColorSpace
  const ink = new THREE.MeshBasicMaterial({ map, transparent: true, toneMapped: false })

  function line(i) {
    const plane = new THREE.PlaneGeometry(1, .5)
    const uv = plane.attributes.uv
    for (let j = 0; j < uv.count; j++) uv.setY(j, 1 - (i + 1 - uv.getY(j)) / capacity)
    return plane
  }

  function write(entries) {
    pen.clearRect(0, 0, canvas.width, canvas.height)
    pen.textAlign = 'center'
    pen.textBaseline = 'middle'
    entries.forEach((text, i) => {
      pen.fillStyle = color(i, entries.length) === navy ? '#ffffff' : '#101b33'
      pen.font = 'bold 120px system-ui'
      const width = canvas.width - 20, measured = pen.measureText(text).width
      if (measured > width) pen.font = 'bold ' + Math.floor(120 * width / measured) + 'px system-ui'
      pen.fillText(text, row, (i + .5) * row, width)
    })
    map.needsUpdate = true
  }
  return { ink, line, write }
}

export default function luckyWheel({ THREE, shape, ease }) {
  const root = new THREE.Group()
  const wood = new THREE.MeshStandardMaterial({ color: '#8a5a3c', roughness: .7 })
  const metal = new THREE.MeshStandardMaterial({ color: '#d9dee6', roughness: .3, metalness: .8 })
  const glass = new THREE.MeshStandardMaterial({ color: '#fff4d6', emissive: '#ffb347' })

  shape.part(root, 'Post', new THREE.CylinderGeometry(.035, .05, height, 24), wood, [0, height / 2, -.08])
  shape.part(root, 'Foot', new THREE.CylinderGeometry(.24, .27, .05, 48), wood, [0, .025, -.08])
  const pointer = shape.part(root, 'Pointer', new THREE.ConeGeometry(.055, .18, 4).rotateX(Math.PI),
    new THREE.MeshBasicMaterial({ color: '#101b33' }), [0, height + radius - .01, .09])
  shape.part(pointer, 'Arrow', new THREE.ConeGeometry(.038, .13, 4).rotateX(Math.PI),
    new THREE.MeshBasicMaterial({ color: '#ffdc6b' }), [0, .009, .025])

  // The wheel turns around z. Its front faces the audience.
  const wheel = shape.joint(root, 'Wheel', [0, height, 0])
  const letters = lettering(THREE)
  const fields = []
  let wedge = new THREE.CylinderGeometry(radius, radius, .05, 48).rotateX(Math.PI / 2)
  for (let i = 0; i < capacity; i++) {
    const face = new THREE.MeshBasicMaterial({ toneMapped: false })
    const field = shape.joint(wheel, 'Field ' + (i + 1))
    const sector = shape.part(field, 'Wedge', wedge, face)
    const label = shape.part(field, 'Text', letters.line(i), letters.ink, [0, orbit, .028])
    fields.push({ field, sector, label })
    shape.oval(field, 'Lamp', glass, [0, radius - .045, .03], [.018, .018, .014], 16)
  }
  shape.part(wheel, 'Rim', new THREE.TorusGeometry(radius, .022, 16, 96), metal, [0, 0, .02])
  shape.oval(wheel, 'Hub', metal, [0, 0, .03], [.06, .06, .035])

  let count, step, printed
  function resize(size) {
    count = size
    step = 2 * Math.PI / count
    wedge.dispose()
    wedge = new THREE.CylinderGeometry(radius, radius, .05, 48, 1, false, -step / 2, step)
    wedge.rotateX(Math.PI / 2).rotateZ(Math.PI)
    const width = Math.min(.32, 1.75 * orbit * Math.sin(step / 2))
    fields.forEach(({ field, sector, label }, i) => {
      field.visible = i < count
      field.rotation.z = -i * step
      label.scale.setScalar(width)
      sector.geometry = wedge
      sector.material.color.set(color(i, count))
    })
  }

  function update({ fill, spin, light }) {
    if (printed !== fill.values.entries) {
      printed = fill.values.entries
      const entries = printed.split('\n')
      if (count !== entries.length) resize(entries.length)
      letters.write(entries)
    }
    const { values, previous, since } = spin
    const eased = 1 - (1 - Math.min(since / 4, 1)) ** 3
    const travel = values.field - previous.field + values.turns * count
    wheel.rotation.z = (previous.field - 1 + travel * eased) * step
    for (const { field, label } of fields) label.rotation.z = -wheel.rotation.z - field.rotation.z
    glass.emissiveIntensity = 3 * ease(light, 'on', .4)
  }
  return { root, update }
}
