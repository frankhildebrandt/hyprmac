const fields = 8, radius = .55, height = .95
const colors = ['#ff6f61', '#f6d365', '#62c5c6', '#26375f']

export default function luckyWheel({ THREE, shape, ease }) {
  const root = new THREE.Group()
  const wood = new THREE.MeshStandardMaterial({ color: '#8a5a3c', roughness: .7 })
  const metal = new THREE.MeshStandardMaterial({ color: '#d9dee6', roughness: .3, metalness: .8 })
  const glass = new THREE.MeshStandardMaterial({ color: '#fff4d6', emissive: '#ffb347' })

  shape.part(root, 'Post', new THREE.CylinderGeometry(.035, .05, height, 24), wood, [0, height / 2, -.08])
  shape.part(root, 'Foot', new THREE.CylinderGeometry(.24, .27, .05, 48), wood, [0, .025, -.08])
  shape.part(root, 'Pointer', new THREE.ConeGeometry(.04, .11, 24).rotateX(Math.PI), metal,
    [0, height + radius + .05, .04])

  // The wheel turns around z. Its front faces the audience.
  const wheel = shape.joint(root, 'Wheel', [0, height, 0])
  const step = 2 * Math.PI / fields
  for (let i = 0; i < fields; i++) {
    const face = new THREE.MeshStandardMaterial({ color: colors[i % colors.length], roughness: .5 })
    const wedge = new THREE.CylinderGeometry(radius, radius, .05, 12, 1, false, -step / 2, step)
    const field = shape.joint(wheel, 'Field ' + (i + 1))
    field.rotation.z = -i * step
    shape.part(field, 'Wedge', wedge.rotateX(Math.PI / 2).rotateZ(Math.PI), face)
    shape.oval(field, 'Lamp', glass, [0, radius - .045, .03], [.018, .018, .014], 16)
  }
  shape.part(wheel, 'Rim', new THREE.TorusGeometry(radius, .022, 16, 96), metal)
  shape.oval(wheel, 'Hub', metal, [0, 0, .03], [.06, .06, .035])

  function update({ spin, light }) {
    const { values, previous, since } = spin
    const eased = 1 - (1 - Math.min(since / 4, 1)) ** 3
    const travel = values.field - previous.field + values.turns * fields
    wheel.rotation.z = (previous.field - 1 + travel * eased) * step
    glass.emissiveIntensity = 3 * ease(light, 'on', .4)
  }
  return { root, update }
}
