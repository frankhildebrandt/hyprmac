/** Turn an add-on module into an item for the stage. The source is its URL. */
import { breath, rest } from './breath.mjs'
import { kit } from './kit.mjs'
import { checked } from './pastime.mjs'

const importModule = source => import(source)

/** prepare receives the root of every item, what it will replace and its source, before the item counts as loaded. */
export function loader(open = importModule, prepare = () => {}) {
  const pending = new Set()

  /**
   * The sign for loading appears before a large item holds up the page. WebKit paints the canvases of the item only
   * after create() has returned, for about as long as create() took. Using them earlier would hold up the stage.
   */
  async function make(create, source) {
    await breath()
    const start = performance.now(), item = await create(kit(source))
    await rest(performance.now() - start)
    return item
  }

  async function build(source, predecessor) {
    const { default: create } = await open(source)
    if (typeof create !== 'function') throw new Error('Expected a function as the default export')
    const item = await make(create, source)
    if (!item?.root?.isObject3D) throw new Error('Expected { root } with a Three.js object')
    checked(item.pastime)
    await prepare(item.root, predecessor, source)
    return item
  }

  function create(source, predecessor) {
    const work = build(source, predecessor).finally(() => pending.delete(work))
    pending.add(work)
    return work
  }

  /** Wait until every requested add-on is on the stage or has failed. */
  async function settled() {
    while (pending.size) await Promise.allSettled(pending)
  }
  return { create, settled }
}
