/** A cube of light that grows out of the grid when the figure wants to sit down. */
import {
  BoxGeometry, EdgesGeometry, Group, LineBasicMaterial, LineSegments, MathUtils, Mesh, MeshStandardMaterial,
} from 'three'

const { degToRad, smoothstep } = MathUtils
/** The top carries the legs of the figure in its usual size. */
const size = [.44, .322, .34]

export function seat(scene) {
  const root = new Group(), shape = new BoxGeometry(...size).translate(0, size[1] / 2, 0)
  root.name = 'Seat'
  const body = new Mesh(shape, new MeshStandardMaterial({
    color: '#0d3f5c', emissive: '#1b9fd0', emissiveIntensity: .22, roughness: .35, transparent: true,
  }))
  const edges = new LineSegments(new EdgesGeometry(shape), new LineBasicMaterial({ color: '#7fe9ff', transparent: true, toneMapped: false }))
  body.castShadow = body.receiveShadow = true
  root.add(body, edges)
  root.visible = false
  scene.add(root)

  /** The edges appear first and glow until the cube is complete. */
  function draw(place, time) {
    root.visible = Boolean(place?.amount)
    if (!root.visible) return
    root.position.set(place.x, 0, place.z)
    root.rotation.y = degToRad(place.yaw)
    root.scale.y = Math.max(.001, place.amount)
    body.material.opacity = .82 * smoothstep(place.amount, .2, 1)
    edges.material.opacity = smoothstep(place.amount, 0, .15) * (.85 + .15 * Math.sin(2 * time))
  }
  return { draw }
}
