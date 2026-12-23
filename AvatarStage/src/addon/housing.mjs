/** A static casing in metres. Leave room for the lens and for a beam even at cinema scale. */
import {
  Box3, BufferGeometry, Group, LessEqualDepth, Matrix4, Mesh, MeshBasicMaterial, MeshStandardMaterial,
  NormalBlending, Object3D, Vector3,
} from 'three'

const tolerance = 1e-6

function solid(material) {
  return [MeshBasicMaterial, MeshStandardMaterial].includes(material?.constructor)
    && material.visible && material.opacity === 1 && !material.transparent && !material.alphaTest
    && material.depthWrite && material.depthTest && material.depthFunc === LessEqualDepth && material.colorWrite
    && material.blending === NormalBlending && !material.polygonOffset && !material.stencilWrite && !material.wireframe
    && Object.values(material).every(value => !value?.isTexture
      && (!value?.isColor || value.toArray().every(Number.isFinite))
      && (typeof value !== 'number' || Number.isFinite(value)))
}

function vertices(geometry) {
  const { position } = geometry.attributes
  if (!(geometry instanceof BufferGeometry) || !position || position.itemSize !== 3 || !position.count
    || Object.keys(geometry.morphAttributes).length || geometry.isInstancedBufferGeometry
    || !Object.values(geometry.attributes).every(a => a.count === position.count && a.array.every(Number.isFinite))
    || geometry.index && !geometry.index.array.every(i => i >= 0 && i < position.count)) {
    throw new Error('Expected finite static geometry')
  }
  return position.count
}

function independent(root, model) {
  const room = new Set()
  root.traverse(part => {
    room.add(part)
    if (part.geometry) room.add(part.geometry)
    for (const material of [part.material ?? []].flat()) room.add(material)
  })
  const seen = new Set()
  let count = 0
  function visit(part, parent) {
    if (seen.has(part) || part.parent !== parent || !part.visible || part.layers.mask !== 1
      || ![Mesh, Group, Object3D].includes(part.constructor) || !part.matrixAutoUpdate || !part.matrixWorldAutoUpdate) {
      throw new Error('Expected a tree of visible groups and meshes')
    }
    seen.add(part)
    if (part.isMesh) {
      if (!solid(part.material)) throw new Error('Expected opaque basic or standard materials without maps')
      count += vertices(part.geometry)
    }
    if (seen.size > 128 || count > 100000) throw new Error('Projector model too complex')
    if (room.has(part) || room.has(part.geometry) || room.has(part.material)) {
      throw new Error('Use separate projector objects, geometries and materials')
    }
    for (const child of part.children) visit(child, part)
  }
  visit(model, null)
}

function fit(root, model, outlet) {
  if (!(outlet instanceof Vector3) || !model?.isObject3D) throw new Error('Expected model and outlet together')
  if (model.parent) throw new Error('Expected a detached projector model')
  independent(root, model)
  model.updateMatrix()
  if (!model.matrix.equals(new Matrix4())) throw new Error('Leave the model root at its origin')
  const { x, y, z } = outlet
  const { min, max } = new Box3().setFromObject(model, true)
  if (![x, y, z, ...min, ...max].every(Number.isFinite)
    || y < .04 || y > .14 || Math.abs(min.y) > tolerance || Math.abs(max.y - y) > tolerance
    || Math.min(x - min.x, max.x - x, z - min.z, max.z - z) < .056 - tolerance
    || Math.max(x - min.x, max.x - x) > .21 + tolerance || Math.max(z - min.z, max.z - z) > .16 + tolerance) {
    throw new Error('Check the projector dimensions and outlet on the top surface')
  }
}

/** Only the stage moves the casing. Check the original parts before Three traverses them again. */
function watch(part) {
  const { parent, material, geometry } = part
  const children = [...part.children], matrix = part.matrix.clone()
  const buffers = geometry ? [...Object.values(geometry.attributes), geometry.index].filter(Boolean) : []
  const versions = buffers.map(buffer => buffer.version)
  return () => {
    part.updateMatrix()
    return part.parent === parent && part.visible && part.matrix.equals(matrix)
      && children.length === part.children.length && children.every((child, i) => child === part.children[i])
      && part.material === material && part.geometry === geometry
      && buffers.every((buffer, i) => buffer.version === versions[i])
      && (!material || material.color.toArray().every(Number.isFinite) && material.depthWrite && material.depthTest)
  }
}

export function housing(root, model, outlet) {
  fit(root, model, outlet)
  const mount = new Group().add(model), point = outlet.clone(), checks = []
  const resources = new Set()
  model.traverse(part => {
    part.renderOrder = part.isMesh ? 1 : 0
    part.castShadow = false
    if (part.isMesh) {
      part.material.transparent = true
      resources.add(part.material)
      resources.add(part.geometry)
    }
    checks.push(watch(part))
  })

  function verify(description) {
    if (description.model !== model || !point.equals(description.outlet) || !checks.every(check => check())) {
      throw new Error('Keep the model and outlet static')
    }
  }

  function dispose() {
    mount.removeFromParent()
    model.removeFromParent()
    for (const resource of resources) resource.dispose()
  }

  return { model: mount, outlet: point, verify, dispose }
}
