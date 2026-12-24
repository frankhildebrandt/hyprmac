/** Read a text aloud without sound: which shape the mouth has and which word is spoken at a share of the time. */
import { MathUtils } from 'three'

const { lerp, smoothstep } = MathUtils

/** Viseme, opening and width of the mouth. The names are the usual ones of rigged faces. */
const shapes = {
  aa: [.62, 1.02], AE: [.44, 1.1], E: [.34, 1.1], I: [.2, 1.16], O: [.42, .72], OE: [.34, .74], U: [.24, .56], UE: [.2, .6],
  PP: [0, .92], FF: [.05, .98], TH: [.14, 1], DD: [.16, 1.02], nn: [.12, 1], SS: [.08, 1.1], CH: [.16, .7], kk: [.2, .98], RR: [.22, .9],
}

/** Longer groups first. A diphthong moves through two shapes. */
const sounds = [
  ['sch', 'CH'], ['tsch', 'CH'], ['chs', 'kk', 'SS'], ['ch', 'kk'], ['sh', 'CH'], ['ck', 'kk'], ['ph', 'FF'], ['th', 'TH'], ['ng', 'nn'],
  ['ei', 'aa', 'I'], ['ai', 'aa', 'I'], ['au', 'aa', 'U'], ['eu', 'O', 'I'], ['äu', 'O', 'I'], ['ou', 'O', 'U'], ['ie', 'I'], ['ee', 'E'], ['oo', 'U'],
  ['a', 'aa'], ['ä', 'AE'], ['e', 'E'], ['i', 'I'], ['o', 'O'], ['ö', 'OE'], ['u', 'U'], ['ü', 'UE'], ['y', 'UE'],
  ['p', 'PP'], ['b', 'PP'], ['m', 'PP'], ['f', 'FF'], ['v', 'FF'], ['w', 'FF'], ['t', 'DD'], ['d', 'DD'], ['l', 'DD'], ['n', 'nn'],
  ['s', 'SS'], ['z', 'SS'], ['ß', 'SS'], ['c', 'SS'], ['x', 'kk', 'SS'], ['j', 'I'], ['k', 'kk'], ['g', 'kk'], ['q', 'kk'], ['h', 'E'], ['r', 'RR'],
].sort(([a], [b]) => b.length - a.length)
const vowels = new Set(['aa', 'AE', 'E', 'I', 'O', 'OE', 'U', 'UE'])
/** Foreign letters still move the mouth. A digit is spoken as a whole word. */
const unknown = ['?', 'aa', 'nn'], digit = ['?', 'aa', 'nn', 'E', 'nn']

export const closed = { mouth: [0, 1], visemes: {} }

/** Opening and width of a mouth that mixes several shapes. */
export const shapeOf = visemes => closed.mouth.map((rest, i) =>
  Object.entries(visemes).reduce((sum, [name, weight]) => sum + weight * (shapes[name][i] - rest), rest))

function shapesOf(word) {
  const list = []
  for (let rest = word.toLowerCase().normalize('NFC'); rest;) {
    const [letters, ...names] = sounds.find(([group]) => rest.startsWith(group)) ?? (/^\p{N}/u.test(rest) ? digit : /^\p{L}/u.test(rest) ? unknown : ['?'])
    list.push(...names)
    rest = rest.slice(letters.length)
  }
  return list
}

const weight = name => vowels.has(name) ? 1.6 : 1
const total = names => names.reduce((sum, name) => sum + weight(name), 0)

/** When each word starts and ends if nobody has listened: by its shapes, with a short pause after it. */
function estimate(words, shapes) {
  let time = 0
  const spans = words.map((word, i) => {
    const span = [time, time + total(shapes[i])]
    time = span[1] + (/[.!?:;,–]$/.test(word) ? 2 : .5)
    return span
  })
  return spans.map(span => span.map(value => value / (time || 1)))
}

/**
 * Every word has a start and an end from 0 to 1. Its shapes divide that time, a vowel gets more than a consonant.
 * The mouth stays closed between two words.
 */
export function readout(text, times) {
  const words = text.split(/\s+/).filter(Boolean), names = words.map(shapesOf)
  const spans = times ?? estimate(words, names)
  const beats = words.flatMap((_, i) => {
    const [start, end] = spans[i], pace = (end - start) / (total(names[i]) || 1)
    let time = start
    const list = names[i].map(name => {
      const length = weight(name) * pace
      time += length
      return { name, middle: time - length / 2 }
    })
    return [...list, { middle: end }, { middle: spans[i + 1]?.[0] ?? 1 }]
  })

  /** Two neighbouring shapes blend. The share runs from 0 to 1. */
  function at(place) {
    const next = beats.findIndex(({ middle }) => middle > place)
    const b = beats[next] ?? { middle: 1 }, a = beats[(next < 0 ? beats.length : next) - 1] ?? { middle: 0 }
    const t = smoothstep(place, lerp(a.middle, b.middle, .15), lerp(a.middle, b.middle, .85))
    const [from, to] = [a, b].map(({ name }) => shapes[name] ?? closed.mouth)
    const visemes = {}
    for (const [name, weight] of [[a.name, 1 - t], [b.name, t]]) {
      if (name && weight) visemes[name] = (visemes[name] ?? 0) + weight
    }
    return { mouth: from.map((value, i) => lerp(value, to[i], t)), visemes, word: Math.max(0, spans.findLastIndex(([start]) => start <= place)) }
  }
  return { words, at }
}
