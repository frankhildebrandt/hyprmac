import { MeshPhysicalMaterial, MeshStandardMaterial } from 'three'

export const colors = { skin: '#62c5c6', pale: '#e2f7ee', deep: '#3f9ca3', coral: '#ff6f61', blush: '#f79a8b' }

const fabric = (name, color) => new MeshPhysicalMaterial({
  name, color, roughness: .82, sheen: .5, sheenRoughness: .55, sheenColor: '#8fa6d8',
})
const soft = (name, color, options) => new MeshPhysicalMaterial({
  name, color, roughness: .42, clearcoat: .28, clearcoatRoughness: .38, ...options,
})

export const palette = () => ({
  skin: soft('Skin', colors.skin),
  face: soft('Face', '#ffffff', { vertexColors: true }),
  gill: soft('Gill', '#ffffff', { vertexColors: true, roughness: .5 }),
  fin: soft('Fin', colors.coral, { transparent: true, opacity: .82, side: 2 }),
  mark: soft('Mark', colors.deep),
  jacket: fabric('Jacket', '#26375f'),
  lining: fabric('Lining', colors.coral),
  trousers: fabric('Trousers', '#3a3f4c'),
  shoe: soft('Shoe', '#f6f4ef', { roughness: .55 }),
  sole: soft('Sole', colors.coral, { roughness: .6 }),
  metal: new MeshStandardMaterial({ name: 'Zip', color: '#dfe5ee', roughness: .28, metalness: .85 }),
  eye: new MeshPhysicalMaterial({ name: 'Eye', color: '#0c1626', roughness: .08, clearcoat: 1, clearcoatRoughness: .04 }),
  glint: new MeshStandardMaterial({ name: 'Glint', color: '#ffffff', emissive: '#ffffff', emissiveIntensity: .8 }),
  mouth: new MeshStandardMaterial({ name: 'Mouth', color: '#ffffff', vertexColors: true, roughness: .6, side: 2 }),
  lip: soft('Lip', '#2f7f88'),
})
