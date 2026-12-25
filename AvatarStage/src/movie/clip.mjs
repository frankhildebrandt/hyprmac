/** Load a movie that HyprAvatar has prepared: one line of JSON, then the compressed frames. */
import { liveTexture } from '../live.mjs'
import { player } from './player.mjs'

const decoded = text => Uint8Array.from(atob(text), letter => letter.charCodeAt(0))
const micro = 1e6

export function parse(buffer) {
  const bytes = new Uint8Array(buffer), end = bytes.indexOf(10)
  const header = JSON.parse(new TextDecoder().decode(bytes.subarray(0, end)))
  let start = end + 1
  const samples = header.samples.map(sample => ({ ...sample, data: bytes.subarray(start, start += sample.size) }))
  return { ...header, description: decoded(header.description), samples }
}

/** The decoder of the browser with times in seconds. After a fault it stays silent and the last picture remains. */
const decoderOf = ({ codec, description }, fail) => output => {
  const decoder = new VideoDecoder({
    output: frame => output({ time: frame.timestamp / micro, frame, close: () => frame.close() }), error: fail,
  })
  decoder.configure({ codec, description })
  return {
    decode({ time, isKey, data }) {
      if (decoder.state !== 'configured') return
      decoder.decode(new EncodedVideoChunk({ type: isKey ? 'key' : 'delta', timestamp: Math.round(time * micro), data }))
    },
    flush: () => decoder.flush().catch(() => {}),
    close: () => { if (decoder.state !== 'closed') decoder.close() },
  }
}

/** A texture that shows the movie at the time that play receives. seconds tells how long it runs. */
export async function loadClip(url, fail) {
  const response = await fetch(url)
  if (!response.ok) throw new Error('Cannot load the movie')
  const clip = parse(await response.arrayBuffer()), { width, height, seconds } = clip
  const canvas = Object.assign(document.createElement('canvas'), { width, height }), context = canvas.getContext('2d')
  const texture = liveTexture(canvas, { isOpaque: true })
  texture.generateMipmaps = false
  texture.minFilter = texture.magFilter
  const movie = player(clip, ({ frame }) => {
    context.drawImage(frame, 0, 0, width, height)
    texture.needsUpdate = true
  }, decoderOf(clip, fail))
  texture.seconds = seconds
  texture.play = (time, isLoop) => movie.show(isLoop ? time % seconds : time)
  texture.settled = movie.settled
  texture.addEventListener('dispose', movie.dispose)
  movie.show(0)
  await movie.settled()
  movie.show(0)
  return texture
}
