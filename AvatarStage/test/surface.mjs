/** A drawing surface that only records text, colours and pictures. Every letter is half as wide as the font is high. */
export function surface() {
  const written = [], colours = [], pictures = [], saved = []
  let scale = 1
  const context = new Proxy({ font: '', globalAlpha: 1, canvas: { width: 1920, height: 1080 } }, {
    get(target, name) {
      if (Object.hasOwn(target, name)) return target[name]
      if (name === 'scale') return share => { scale *= share }
      if (name === 'getTransform') return () => ({ a: scale, d: scale, e: 0, f: 0 })
      if (name === 'drawImage') return (...place) => pictures.push(place)
      if (name === 'measureText') return text => ({ width: text.length * parseFloat(target.font.match(/(\d+)px/)[1]) / 2 })
      if (name === 'fillText') return (text, x, y) => written.push({ text, x, y, alpha: target.globalAlpha, align: target.textAlign, size: parseFloat(target.font.match(/(\d+)px/)[1]) })
      if (name === 'save') return () => saved.push([target.globalAlpha, scale])
      if (name === 'restore') return () => { [target.globalAlpha, scale] = saved.pop() }
      if (/^create.*Gradient$/.test(name)) return () => ({ addColorStop() {} })
      return () => {}
    },
    set(target, name, value) {
      if (name === 'fillStyle') colours.push(value)
      target[name] = value
      return true
    },
  })
  return { context, written, colours, pictures }
}
