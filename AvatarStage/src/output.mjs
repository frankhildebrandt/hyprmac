/** The stage as the picture of a camera. BetterCam shows it to video apps in place of the webcam. */
const micro = 1e6
/** The level is an upper limit. The picture decides which one the stream really gets. */
const codec = 'avc1.640034'
/** So many pictures may be on their way. Later ones are left out before compression, so the others stay decodable. */
const ahead = 2

/** Compresses the canvas at once. take receives every packet: the setup of the decoder comes with the first one. */
export function compressing(canvas, { width, height, fps, bitrate }, take, fail) {
  const encoder = new VideoEncoder({
    output(chunk, { decoderConfig } = {}) {
      const data = new Uint8Array(chunk.byteLength)
      chunk.copyTo(data)
      const setup = decoderConfig?.description && new Uint8Array(decoderConfig.description)
      take({ setup, isKey: chunk.type === 'key', data })
    },
    error: fail,
  })
  encoder.configure({ codec, width, height, bitrate, framerate: fps, latencyMode: 'realtime', avc: { format: 'avc' } })
  return {
    add(time, isKey) {
      const frame = new VideoFrame(canvas, { timestamp: Math.round(time * micro) })
      encoder.encode(frame, { keyFrame: isKey })
      frame.close()
    },
    close() { if (encoder.state !== 'closed') encoder.close() },
  }
}

/**
 * Decides when to draw. A live picture is drawn at once instead of waiting for the next tick. Ticks fill the gaps, but
 * none comes shortly before a live picture, which would then have to wait for it. All times are in milliseconds.
 */
export function timing(fps, now = () => performance.now()) {
  const step = 1000 / fps
  let drawn = -Infinity, arrived = -Infinity, interval = Infinity
  const isEarly = time => time - drawn < step / 2
  /** The next live picture is about to come, or comes soon enough after the last one that was drawn. */
  const isExpected = time => {
    const next = arrived + interval, left = next - time
    return left > -step / 2 && (left < step / 2 || next - drawn < 1.25 * step)
  }
  function take(isDue, time) {
    if (isDue) drawn = time
    return isDue
  }
  return {
    tick() {
      const time = now()
      return take(!isEarly(time) && !isExpected(time), time)
    },
    arrive() {
      const time = now()
      interval = time - arrived
      arrived = time
      return take(!isEarly(time), time)
    },
  }
}

/**
 * Draws the stage in the size of the camera and sends every picture. HyprAvatar calls tick for each of them, because
 * WebKit slows down the timers of a page that nobody sees. A live picture calls arrive. send answers when a packet has
 * left, so a slow receiver only costs pictures. fail ends the stream with its reason.
 */
export function output(canvas, { draw, send, fail }, { encode = compressing, time = timing } = {}) {
  let stream

  function start(format) {
    stop()
    let waiting = 0, count = 0
    const own = {}
    const broken = error => {
      if (stream !== own) return
      stop()
      fail(error)
    }
    const encoder = encode(canvas, format, packet => {
      if (stream !== own) return
      send(packet).then(() => { waiting -= 1 }, broken)
    }, broken)
    const clock = time(format.fps)
    function shoot() {
      draw()
      waiting += 1
      try { encoder.add(count / format.fps, count === 0) } catch (error) { return broken(error) }
      count += 1
    }
    own.tick = () => { if (waiting < ahead && clock.tick()) shoot() }
    own.arrive = () => { if (waiting < ahead && clock.arrive()) shoot() }
    own.close = encoder.close
    stream = own
  }

  function stop() {
    const last = stream
    stream = undefined
    last?.close()
  }
  return { start, stop, tick: () => stream?.tick(), arrive: () => stream?.arrive(), get isRunning() { return Boolean(stream) } }
}
