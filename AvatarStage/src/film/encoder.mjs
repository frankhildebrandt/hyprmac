/** Compresses what a canvas shows as H.264. WebKit leaves that to the video chip, so no picture has to leave the graphics card. */

const micro = 1e6
/** The level is an upper limit. The picture decides which one the film really gets. */
const codec = 'avc1.640034'
/** Seconds between two pictures that stand for themselves, so that a player can jump there. */
const interval = 2
/** So many pictures may wait for the chip. */
const ahead = 4

export function encoderOf(canvas) {
  const context = canvas.getContext('webgl2')

  return ({ width, height, fps, bitrate }) => {
    let pictures = [], setup, fault, wake = () => {}
    const encoder = new VideoEncoder({
      output(chunk, { decoderConfig } = {}) {
        if (decoderConfig?.description) setup ??= new Uint8Array(decoderConfig.description).toBase64()
        const data = new Uint8Array(chunk.byteLength)
        chunk.copyTo(data)
        pictures.push({ index: Math.round(chunk.timestamp * fps / micro), isKey: chunk.type === 'key', data: data.toBase64() })
      },
      error(error) {
        fault = error
        wake()
      },
    })
    encoder.addEventListener('dequeue', () => wake())
    encoder.configure({ codec, width, height, bitrate, framerate: fps, avc: { format: 'avc' } })

    function check() {
      if (fault) throw fault
      if (context.isContextLost()) throw new Error('The graphics card has dropped the stage')
    }

    /** The canvas has just been drawn. */
    async function add(index) {
      check()
      const frame = new VideoFrame(canvas, { timestamp: Math.round(index * micro / fps), duration: Math.round(micro / fps) })
      encoder.encode(frame, { keyFrame: index % (interval * fps) === 0 })
      frame.close()
      while (!fault && encoder.encodeQueueSize > ahead) await new Promise(resolve => { wake = resolve })
    }

    /** What has been compressed since the last time. The setup is what a decoder needs to know first. */
    function take() {
      check()
      const done = { setup, pictures }
      pictures = []
      return done
    }
    return { add, take, finish: () => encoder.flush() }
  }
}
