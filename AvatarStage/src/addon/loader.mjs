/** Turn an add-on module into an item for the stage. The source is its URL. */
import { kit } from './kit.mjs'

const importModule = source => import(source)

export function loader(open = importModule) {
  const pending = new Set()

  async function build(source) {
    const { default: create } = await open(source)
    if (typeof create !== 'function') throw new Error('Expected a function as the default export')
    const item = await create(kit(source))
    if (!item?.root?.isObject3D) throw new Error('Expected { root } with a Three.js object')
    return item
  }

  function create(source) {
    const work = build(source).finally(() => pending.delete(work))
    pending.add(work)
    return work
  }

  /** Wait until every requested add-on is on the stage or has failed. */
  async function settled() {
    while (pending.size) await Promise.allSettled(pending)
  }
  return { create, settled }
}
