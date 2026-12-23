/** The colours of all cards. A company only names a few of its own, the others follow from them. */
import { blend, luminance, readable } from './colour.mjs'

const system = 'ui-sans-serif, system-ui, sans-serif'

export const hologram = {
  ink: '#f3f9fd', soft: '#9db4c6', accent: '#46d6ff',
  further: ['#ff9f55', '#9a86ff', '#4fe3aa', '#ffd267', '#ff7596', '#74b9ff', '#c5ef7c'],
  /** What lies behind texts and between shapes, and the lowest value of a heatmap. */
  ground: '#0a1a27', low: '#11303f',
  ratings: { good: '#4fe3aa', warning: '#ffc857', bad: '#ff6b81' },
  code: { word: '#ff8fb8', text: '#9be6a8', number: '#ffc46b', note: '#7189a0' },
  glow: 1, typeface: system, boldface: system,
}

/** On paper nothing glows, and the signal colours are darker. */
const paper = {
  glow: 0, ink: '#16202a',
  ratings: { good: '#178a54', warning: '#c27c00', bad: '#d0304a' },
  code: { word: '#b3246c', text: '#1c7a3e', number: '#a05600', note: '#66788a' },
}

/** Darker and lighter relatives of a colour, for charts with more parts than the company has colours. */
const relatives = [['ink', .4], ['ground', .45], ['ink', .7], ['ground', .7], ['ink', .2], ['ground', .22]]
const most = 8

function chartColours(colours, tones) {
  const more = relatives.flatMap(([tone, share]) => colours.map(colour => blend([[colour, 1 - share], [tones[tone], share]])))
  return [...new Set([...colours, ...more, ...hologram.further])].slice(0, most)
}

export function paletteOf({ colors, background, ink: wanted, soft: quiet }) {
  const ground = blend(background.map(colour => [colour, 1 / background.length])), base = luminance(ground) > .18 ? { ...hologram, ...paper } : hologram
  const ink = readable(wanted ?? base.ink, ground, 7), soft = readable(quiet ?? blend([[ink, .68], [ground, .32]]), ground, 4.5)
  const [accent, ...further] = chartColours(colors, { ink, ground })
  return { ...base, ink, soft, accent, further, ground, low: blend([[ground, .86], [accent, .14]]), background }
}
