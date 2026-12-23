/** Turn an add-on module into an item for the stage. The source is its URL. */
import { kit } from './kit.mjs'

const importModule = source => import(source)

/** prepare receives the root of every item, and what it will replace, before the item counts as loaded. */
export function loader(open = importModule, prepare = () => {}) {
  const pending = new Set()

  async function build(source, predecessor) {
    const { default: create } = await open(source)
    if (typeof create !== 'function') throw new Error('Expected a function as the default export')
    const item = await create(kit(source))
    if (!item?.root?.isObject3D) throw new Error('Expected { root } with a Three.js object')
    await prepare(item.root, predecessor)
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
