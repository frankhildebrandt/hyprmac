/** Checks the pastime that a figure brings along, before the figure counts as loaded. */
import { gestures } from '../motion/gestures.mjs'

const isRange = value => isPair(value) && value[0] >= 1 && value[1] >= value[0]
const isPair = value => Array.isArray(value) && value.length === 2 && value.every(Number.isFinite)
const isFull = value => Array.isArray(value) && value.length > 0

function expect(isFine, message) {
  if (!isFine) throw new Error('Expected ' + message)
}

function checkStop({ at, act, seconds }) {
  expect(at === undefined || isPair(at), 'at of a stop as [x, z] in metres from the mark')
  expect(seconds === undefined || isRange(seconds), 'seconds of a stop as [least, most] from 1')
  expect(!act || act === 'sit' || act in gestures || seconds, 'seconds for the own act ' + act)
}

/** Returns the pastime itself. A figure without one stays at its mark. */
export function checked(pastime) {
  if (pastime === undefined) return
  const { wait, ways, greetings = [] } = pastime
  expect(wait === undefined || isRange(wait), 'wait of the pastime as [least, most] seconds from 1')
  expect(isFull(ways) && ways.every(isFull), 'ways of the pastime as lists of stops')
  ways.flat().forEach(checkStop)
  for (const name of greetings) expect(name in gestures, 'greetings that are gestures, not ' + name)
  return pastime
}
