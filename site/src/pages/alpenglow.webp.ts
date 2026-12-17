import sharp from 'sharp'
import { mix, smoothstep } from 'slop3.js/animation/interpolation'
import { hashAt, noise } from 'slop3.js/terrain/noise'

const width = 1560
const height = 1440
const sunX = 0.65

/** Layer shorter wavelengths onto the silhouette and break up the light on the slopes. */
function relief(x: number, z: number, seed: number) {
  let value = 0
  for (let scale = 1; scale < 280; scale *= 2.1) {
    value += (noise(x * scale, z * scale, seed) - 0.5) / scale ** 0.87
  }
  return value
}

/** Render the artwork once at build time. The browser only needs the finished WebP. */
export async function GET() {
  const pixels = new Uint8ClampedArray(width * height * 3)
  function paint(x: number, y: number, red: number, green: number, blue: number) {
    const grain = (hashAt(x, y, 0, 4) - 0.5) * 14
    const index = (x + y * width) * 3
    pixels[index] = red + grain
    pixels[index + 1] = green + grain
    pixels[index + 2] = blue + grain
  }

  for (let column = 0; column < width; column++) {
    const x = column / width
    for (let row = 0; row < height * 0.82; row++) {
      const y = row / height
      const radius = Math.hypot(((x - sunX) * width) / height, y - 0.657)
      const glow = Math.exp(-6 * radius)
      const disk = smoothstep(0.124, 0.122, radius)
      const mist = relief(x * 2, (y + x * 0.055) * 27, 5)
      const dusk = smoothstep(0.24, 0.73, y + mist * 0.047)
      const star = hashAt(column, row, 0, 3) > 0.9988 ? 140 * (1 - dusk) : 0
      paint(
        column,
        row,
        mix(14 + dusk ** 1.6 * 270 + glow * 245 + star, 255, disk),
        mix(12 + dusk * 14 + glow ** 1.2 * 238 + star, 255 - (y - 0.5) * 275, disk),
        mix(34 + dusk * 76 + glow * 68 + star + mist * 18, 245 - (y - 0.5) * 685, disk),
      )
    }
  }

  const ridges = [
    [0.706, 0.12, 0.145, 246, 94, 97],
    [0.736, -0.21, 0.125, 195, 40, 89],
    [0.765, 0.27, 0.19, 114, 22, 83],
    [0.84, -0.29, 0.17, 58, 15, 65],
    [0.915, 0.33, 0.245, 28, 12, 47],
    [0.985, -0.25, 0.19, 12, 10, 26],
  ]

  for (const [seed, [level, slope, amplitude, r, g, b]] of ridges.entries()) {
    const horizon = new Int32Array(width).fill(height)
    for (let depth = 420; depth >= 0; depth--) {
      const z = depth / height
      let previous = 0
      for (let column = 0; column < width; column++) {
        const x = column / width
        const base = level + slope * (x - 0.5)
        const y = base + z + amplitude * relief(4 * x + z, z * 5, seed + 17)
        const light = Math.max(0, (y - previous) * width * (sunX - x))
        previous = y
        const edge = Math.floor(y * height)
        if (edge >= horizon[column]) continue
        const sun = Math.min(1, light * 0.75) * Math.exp(-z * 17)
        const fog = smoothstep(0, 0.16, y - level) * (1 - seed / ridges.length)
        for (let row = edge; row < horizon[column]; row++) {
          paint(
            column,
            row,
            r + sun * 125 + fog * 165,
            g + sun * 34 + fog * 27,
            b + sun * 28 + fog * 47,
          )
        }
        horizon[column] = edge
      }
    }
  }

  const image = await sharp(pixels, { raw: { width, height, channels: 3 } })
    .webp({ quality: 88 })
    .toBuffer()
  return new Response(new Uint8Array(image), { headers: { 'Content-Type': 'image/webp' } })
}
