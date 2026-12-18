import config from '../../Examples/config.lua?raw'

const modes = [
  { name: 'Dwindle', icon: 'dwindle' },
  { name: 'Master', icon: 'master' },
  { name: 'Floating', icon: 'floating' },
] as const

/** Keep keycaps and the copyable snippet in sync with the shipped Ctrl+Option bindings. */
export const shortcuts = modes.map((mode) => {
  const action =
    mode.icon === 'floating'
      ? '"window.set_floating", "focused", true'
      : `"layout.set", "${mode.icon}"`
  const binding = config.split('\n').find((line) => line.endsWith(`, ${action})`))
  const key = binding?.match(/^bind\("ctrl\+alt\+([a-z])", /)?.[1]
  if (!binding || !key) throw new Error('Missing Ctrl+Option binding for ' + mode.name)
  return { ...mode, key: key.toUpperCase(), args: binding.slice(5, -1).split(', ') }
})
