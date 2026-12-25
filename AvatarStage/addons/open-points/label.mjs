/** One line of light: a large number with its keyword. It needs no light of the stage to be legible. */
const width = 1.08, height = .28, density = 900
const halo = '#031826', aura = '#1fa8d8', font = 'px "Avenir Next", system-ui, sans-serif'
const looks = {
  open: { number: '#6fe6ff', text: '#ffffff' },
  decided: { number: '#58ffa2', text: '#d2ffe4' },
}

/** Shrink the text into the space. The smallest size cuts it off. */
function fit(pen, text, space, [largest, smallest]) {
  const measure = (words, size) => {
    pen.font = '600 ' + size + font
    return pen.measureText(words).width
  }
  const size = Math.max(smallest, Math.min(largest, Math.floor(largest * space / measure(text, largest))))
  if (measure(text, size) <= space) return text
  const letters = Array.from(text)
  while (letters.length && measure(letters.join('') + '…', size) > space) letters.pop()
  return letters.join('').trimEnd() + '…'
}

export function label(THREE) {
  const canvas = document.createElement('canvas')
  canvas.width = width * density
  canvas.height = height * density
  const pen = canvas.getContext('2d'), map = new THREE.CanvasTexture(canvas)
  map.colorSpace = THREE.SRGBColorSpace
  map.anisotropy = 8
  const ink = new THREE.MeshBasicMaterial({ map, transparent: true, depthWrite: false, toneMapped: false, fog: false })
  const mesh = new THREE.Mesh(new THREE.PlaneGeometry(width, height), ink)
  mesh.name = 'Label'
  mesh.renderOrder = 2
  let printed

  /** Light surrounds the letters. Their dark halo keeps the letters legible in front of a white wall. */
  function glow(text, x, colour) {
    pen.strokeStyle = halo
    pen.lineWidth = 11
    for (const [shine, blur] of [[aura, 26], [halo, 16]]) {
      pen.shadowColor = shine
      pen.shadowBlur = blur
      pen.strokeText(text, x, canvas.height / 2)
    }
    pen.shadowBlur = 0
    pen.fillStyle = colour
    pen.fillText(text, x, canvas.height / 2)
  }

  function write({ number, text, isDecided }) {
    const look = isDecided ? looks.decided : looks.open, words = isDecided ? '✓ ' + text : text
    const next = [number, words].join('\n')
    if (next === printed) return
    printed = next
    pen.clearRect(0, 0, canvas.width, canvas.height)
    pen.lineJoin = 'round'
    pen.textBaseline = 'middle'
    pen.textAlign = 'center'
    const middle = canvas.width * .15, start = canvas.width * .3
    glow(fit(pen, number, canvas.width * .22, [244, 100]), middle, look.number)
    pen.textAlign = 'left'
    glow(fit(pen, words, canvas.width - start - 20, [126, 70]), start, look.text)
    map.needsUpdate = true
  }
  return { mesh, write }
}
