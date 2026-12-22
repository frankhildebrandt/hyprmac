/** Everything an add-on receives. File names are relative to the folder of its main module. */
import * as THREE from 'three'
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'
import * as shape from '../shape.mjs'
import { ease } from './ease.mjs'

/** Opaque parts of a loaded model take part in light and shadow like built-in ones. */
function shaded(gltf) {
  gltf.scene.traverse(node => {
    if (node.isMesh) node.castShadow = node.receiveShadow = !node.material.transparent
  })
  return gltf
}

export function kit(source) {
  const url = file => new URL(file, new URL(source, globalThis.location?.href ?? 'avatar://stage/')).href
  return {
    THREE, shape, ease,
    load: {
      model: file => new GLTFLoader().loadAsync(url(file)).then(shaded),
      async texture(file) {
        const texture = await new THREE.TextureLoader().loadAsync(url(file))
        texture.colorSpace = THREE.SRGBColorSpace
        return texture
      },
      json: file => fetch(url(file)).then(answer => answer.json()),
    },
  }
}
