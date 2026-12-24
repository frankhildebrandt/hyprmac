import { BoxGeometry, Group, Mesh, MeshBasicMaterial, Vector3 } from 'three'

export function fixture() {
  const part = new Mesh(new BoxGeometry(.32, .08, .22), new MeshBasicMaterial())
  part.name = 'Bronze'
  part.position.y = .04
  const projector = { model: new Group().add(part), outlet: new Vector3(0, .08, 0) }
  return { root: new Group(), projector }
}
