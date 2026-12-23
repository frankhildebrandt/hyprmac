/** Small parametric building blocks, in metres. */
import {
  BufferGeometry, CatmullRomCurve3, Color, Float32BufferAttribute, Group, Mesh, SphereGeometry,
  TubeGeometry, Vector3,
} from 'three'

const tau = 2 * Math.PI

export function part(parent, name, geometry, material, [x, y, z] = [0, 0, 0]) {
  const mesh = new Mesh(geometry, material)
  mesh.name = name
  mesh.position.set(x, y, z)
  mesh.castShadow = mesh.receiveShadow = !material.transparent
  parent.add(mesh)
  return mesh
}

export function joint(parent, name, [x, y, z] = [0, 0, 0]) {
  const node = new Group()
  node.name = name
  node.position.set(x, y, z)
  parent.add(node)
  return node
}

export function oval(parent, name, material, center, size, sides = 32) {
  const mesh = part(parent, name, new SphereGeometry(1, sides, sides / 2), material, center)
  mesh.scale.set(...size)
  return mesh
}

/** A surface from at(u, v), counted column by column, with v running from top to bottom. */
export function grid(columns, rows, at) {
  const positions = [], indices = []
  const stride = columns + 1
  for (let j = 0; j <= rows; j++) {
    for (let i = 0; i <= columns; i++) {
      positions.push(...at(i / columns, j / rows))
      if (j === rows || i === columns) continue
      const a = j * stride + i, b = a + 1
      indices.push(a, a + stride, b, a + stride, b + stride, b)
    }
  }
  const shape = new BufferGeometry()
  shape.setAttribute('position', new Float32BufferAttribute(positions, 3))
  shape.setIndex(indices)
  shape.computeVertexNormals()
  return shape
}

/** Average the normals where a closed section meets itself. */
export function weld(shape, columns) {
  const normal = shape.attributes.normal
  const a = new Vector3(), b = new Vector3()
  for (let i = 0; i < normal.count; i += columns + 1) {
    a.fromBufferAttribute(normal, i).add(b.fromBufferAttribute(normal, i + columns)).normalize()
    normal.setXYZ(i, a.x, a.y, a.z)
    normal.setXYZ(i + columns, a.x, a.y, a.z)
  }
  return shape
}

/** Revolve [height, radius] pairs from top to bottom. Depth flattens the section. */
export function turned(profile, depth = 1, sides = 48) {
  const curve = new CatmullRomCurve3(profile.map(([y, r]) => new Vector3(r, y, 0)))
  const point = new Vector3()
  return weld(grid(sides, profile.length * 6, (u, v) => {
    curve.getPoint(v, point)
    return [point.x * Math.sin(tau * u), point.y, point.x * Math.cos(tau * u) * depth]
  }), sides)
}

/** Sweep a round section whose radius follows the curve. */
export function taper(points, radius, { segments = 24, sides = 12 } = {}) {
  const curve = new CatmullRomCurve3(points.map(p => new Vector3(...p)))
  const tube = new TubeGeometry(curve, segments, 1, sides, false)
  const { position } = tube.attributes
  const center = new Vector3(), point = new Vector3()
  for (let i = 0; i < position.count; i++) {
    const t = Math.floor(i / (sides + 1)) / segments
    curve.getPointAt(t, center)
    point.fromBufferAttribute(position, i).sub(center).multiplyScalar(radius(t)).add(center)
    position.setXYZ(i, point.x, point.y, point.z)
  }
  tube.computeVertexNormals()
  return weld(tube, sides)
}

/** Colour each vertex by its position. */
export function shade(shape, colorAt) {
  const { position } = shape.attributes
  const tones = [], point = new Vector3(), tone = new Color()
  for (let i = 0; i < position.count; i++) {
    colorAt(point.fromBufferAttribute(position, i), tone)
    tones.push(tone.r, tone.g, tone.b)
  }
  shape.setAttribute('color', new Float32BufferAttribute(tones, 3))
  return shape
}
