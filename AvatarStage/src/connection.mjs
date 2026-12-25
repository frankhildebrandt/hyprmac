/** What BetterCam sends and HyprAvatar passes on. The connection comes back by itself after every fault. */

const second = () => new Promise(done => setTimeout(done, 1000))

/**
 * begin prepares a reader for every connection and gets a function that ends it. The reader has read for the next bytes
 * and close. The answer ends the connection for good.
 */
export function connection(url, begin, { open = fetch, pause = second } = {}) {
  const stop = new AbortController(), { signal } = stop

  async function follow() {
    const response = await open(url, { signal }), source = response.body.getReader()
    const reader = begin(() => source.cancel())
    try {
      for (let next = await source.read(); !next.done; next = await source.read()) reader.read(next.value)
    } finally {
      reader.close()
      source.cancel().catch(() => {})
    }
  }

  async function run() {
    while (!signal.aborted) {
      await follow().catch(() => {})
      if (!signal.aborted) await pause()
    }
  }
  run()
  return () => stop.abort()
}
