/** A drawing surface that only records text and colours. Every letter is half as wide as the font is high. */
export function surface() {
  const written = [], colours = [], saved = []
  const context = new Proxy({ font: '', globalAlpha: 1, canvas: { width: 1920, height: 1080 } }, {
    get(target, name) {
      if (name === 'measureText') return text => ({ width: text.length * parseFloat(target.font.match(/(\d+)px/)[1]) / 2 })
      if (name === 'fillText') return (text, x, y) => written.push({ text, x, y, alpha: target.globalAlpha, align: target.textAlign, size: parseFloat(target.font.match(/(\d+)px/)[1]) })
      if (name === 'save') return () => saved.push(target.globalAlpha)
      if (name === 'restore') return () => { target.globalAlpha = saved.pop() }
      if (/^create.*Gradient$/.test(name)) return () => ({ addColorStop() {} })
      return name in target ? target[name] : () => {}
    },
    set(target, name, value) {
      if (name === 'fillStyle') colours.push(value)
      target[name] = value
      return true
    },
  })
  return { context, written, colours }
}
