/** The app sends these names and limits. StageContractTests.swift compares the same file with the app. */
import assert from 'node:assert/strict'
import { test } from 'node:test'
import contract from './contract.json' with { type: 'json' }
import { shots } from '../src/camera.mjs'
import { values } from '../src/cards/face.mjs'
import { effects as transitions } from '../src/display/blend.mjs'
import { sizes } from '../src/display/layout.mjs'
import { projections } from '../src/display/projection.mjs'
import { track } from '../src/display/track.mjs'
import { durations } from '../src/effects/effects.mjs'
import { gestures } from '../src/motion/gestures.mjs'
import { moods } from '../src/motion/mood.mjs'
import { colours, sign } from '../src/notices/sign.mjs'
import { surface } from './surface.mjs'

test('the stage knows every name of the app and no other', () => {
  const tables = { gestures, moods: { neutral: {}, ...moods }, effects: durations, cameras: shots, notices: colours, projections, transitions }
  for (const [kind, table] of Object.entries(tables)) assert.deepEqual(Object.keys(table).sort(), contract[kind].toSorted(), kind)
  assert.deepEqual(Object.keys(sizes), contract.sizes, 'sizes, the smallest first')
})

test('every notice has a sign', () => {
  for (const kind of contract.notices) sign(surface().context, kind, [0, 0], 1, 1)
})

test('every transition except a cut blends two slides', () => {
  const blends = transition => {
    const shown = track(), slide = source => ({ source, side: 'right', zoom: 1, transition })
    shown.set(slide('a'), 0)
    shown.set(slide('b'), 5)
    return Boolean(shown.at(5.1).outgoing)
  }
  assert.deepEqual(contract.transitions.filter(name => !blends(name)), ['cut'])
})

test('a tile draws as many earlier values as the app accepts', () => {
  const [, ...history] = values({ tiles: [{ value: 1 }] })
  assert.equal(history.length, contract.historyLimit)
})
