export default function gallery({ THREE, shape, ease }) {
  const { part } = shape
  const root = new THREE.Group()
  const plaster = new THREE.MeshStandardMaterial({ color: '#d8d0c3', roughness: .95 })
  const stone = new THREE.MeshStandardMaterial({ color: '#f1ede6', roughness: .8 })
  const oak = ['#a97c50', '#b5875a', '#9d7148'].map(color => new THREE.MeshStandardMaterial({ color, roughness: .62 }))

  // The stage draws soft shadows at y = 0, so the floor lies just below and casts none.
  for (let i = 0; i < 40; i++) {
    const plank = part(root, 'Plank', new THREE.PlaneGeometry(.296, 12).rotateX(-Math.PI / 2), oak[i * 7 % 3],
      [(i - 19.5) * .3, -.005, 1])
    plank.castShadow = false
  }
  const wall = part(root, 'Wall', new THREE.PlaneGeometry(12, 5), plaster, [0, 2.5, -2.4])
  wall.castShadow = false
  part(root, 'Skirting', new THREE.BoxGeometry(12, .12, .03), stone, [0, .06, -2.385])
  for (const side of [-1, 1]) {
    part(root, 'Plinth', new THREE.BoxGeometry(.42, .9, .42), stone, [side * 1.7, .45, -1.5])
  }
  shape.oval(root, 'Sphere', oak[0], [-1.7, 1.1, -1.5], [.2, .2, .2], 48)
  const knot = part(root, 'Knot', new THREE.TorusKnotGeometry(.13, .045, 160, 24), oak[2], [1.7, 1.13, -1.5])

  function update({ exhibit }) {
    knot.rotation.y = THREE.MathUtils.degToRad(ease(exhibit, 'angle', 1.5))
  }
  return { root, update }
}
