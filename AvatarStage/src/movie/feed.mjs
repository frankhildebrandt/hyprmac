/** The live pictures of BetterCam. The connection comes back by itself after every fault. */

const kinds = { delta: 0, key: 1, setup: 2 }
/** Bytes before the payload: its length and its kind. */
const head = 5
/** A decoder with more waiting pictures than this has fallen behind. A new connection catches up. */
const backlog = 30

/** Returns a function for the next bytes, which may end anywhere. take receives every complete packet. */
export function packets(take) {
  let rest = new Uint8Array(0)
  return bytes => {
    const all = new Uint8Array(rest.length + bytes.length)
    all.set(rest)
    all.set(bytes, rest.length)
    const view = new DataView(all.buffer)
    let start = 0
    while (all.length - start >= head) {
      const end = start + head + view.getUint32(start)
      if (end > all.length) break
      take(all[start + 4], all.slice(start + head, end))
      start = end
    }
    rest = all.slice(start)
  }
}

const codecOf = setup => 'avc1.' + [...setup.subarray(1, 4)].map(byte => byte.toString(16).padStart(2, '0')).join('')

/** Decode packets at once. Their times only have to rise, because every picture is shown as soon as it is there. */
function decoding(show, fail) {
  let count = 0
  const decoder = new VideoDecoder({
    output(frame) {
      show(frame)
      frame.close()
    },
    error: fail,
  })
  return {
    take(kind, data) {
      if (kind === kinds.setup) {
        return decoder.configure({ codec: codecOf(data), description: data, optimizeForLatency: true })
      }
      if (decoder.decodeQueueSize > backlog) throw new Error('The stage is late')
      decoder.decode(new EncodedVideoChunk({ type: kind === kinds.key ? 'key' : 'delta', timestamp: count++, data }))
    },
    close() { if (decoder.state !== 'closed') decoder.close() },
  }
}

const second = () => new Promise(done => setTimeout(done, 1000))

/** show receives every picture. The answer ends the connection. */
export function feed(url, show, { open = fetch, decode = decoding, pause = second } = {}) {
  const stop = new AbortController(), { signal } = stop

  async function watch() {
    const response = await open(url, { signal }), reader = response.body.getReader()
    const decoder = decode(show, () => reader.cancel()), read = packets(decoder.take)
    try {
      for (let next = await reader.read(); !next.done; next = await reader.read()) read(next.value)
    } finally {
      decoder.close()
      reader.cancel().catch(() => {})
    }
  }

  async function run() {
    while (!signal.aborted) {
      await watch().catch(() => {})
      if (!signal.aborted) await pause()
    }
  }
  run()
  return () => stop.abort()
}
