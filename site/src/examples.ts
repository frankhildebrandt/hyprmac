import guide from './agents.json'

export const examples = guide.examples.map((example) => {
  const target = example.cli[0] === 'browser' ? 'den Browser' : 'den Desktop'
  return { ...example, effect: example.readOnly ? 'nur lesen' : 'ändert ' + target }
})
