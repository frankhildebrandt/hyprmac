/** Everything an add-on receives. File names are relative to the folder of its main module. */
import * as THREE from 'three'
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'
import { presence } from '../presenter/live.mjs'
import { presenter } from '../presenter/presenter.mjs'
import * as shape from '../shape.mjs'
import { loadTexture } from '../texture.mjs'
import { breath } from './breath.mjs'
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
    THREE, shape, ease, pause: breath,
    /** The figure for a recording that HyprAvatar has prepared. */
    presenter: (file, outline) => presenter(url(file), outline),
    /** The figure for the live camera picture that HyprAvatar passes on. */
    live: () => presence(url('/live')),
    load: {
      model: file => new GLTFLoader().loadAsync(url(file)).then(shaded),
      texture: file => loadTexture(url(file)),
      json: file => fetch(url(file)).then(answer => answer.json()),
    },
  }
}
