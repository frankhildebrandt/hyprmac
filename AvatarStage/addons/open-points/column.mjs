/** The column of light that carries the points. It is dark blue glass at heart, so that light letters also stand out by day. */
const vertexShader = `
  varying float level, facing;
  varying vec2 place;
  void main() {
    vec4 eye = modelViewMatrix * vec4(position, 1.);
    facing = abs(dot(normalize(normalMatrix * normal), normalize(-eye.xyz)));
    level = uv.y;
    place = uv;
    gl_Position = projectionMatrix * eye;
  }`

/** The edge glows, fine rings rise and the top fades out. */
const fragmentShader = `
  varying float level, facing;
  varying vec2 place;
  uniform float strength, seconds, height;
  uniform vec3 tint;
  void main() {
    float ends = smoothstep(0., .03, level) * (1. - smoothstep(.72, 1., level));
    float edge = pow(1. - facing, 3.);
    float rings = pow(.5 + .5 * sin((level * height - seconds * .06) * 110.), 6.);
    float foot = exp(-level * height * 5.);
    float light = strength * (.55 * edge + .07 * rings + .5 * foot);
    float glass = .56 * strength * smoothstep(0., .5, facing);
    vec3 colour = mix(vec3(.004, .055, .11), tint, clamp(light, 0., 1.));
    gl_FragColor = vec4(colour, 1.);
    #include <colorspace_fragment>
    float alpha = ends * max(glass, light);
    gl_FragColor = vec4(gl_FragColor.rgb, alpha);
  }`

export function column(THREE, radius) {
  const material = new THREE.ShaderMaterial({
    uniforms: {
      strength: { value: 1 }, seconds: { value: 0 }, height: { value: 1 }, tint: { value: new THREE.Color('#46d6ff') },
    },
    vertexShader, fragmentShader, transparent: true, depthWrite: false, toneMapped: false,
  })
  const mesh = new THREE.Mesh(new THREE.CylinderGeometry(radius, radius * .93, 1, 64, 1, true).translate(0, .5, 0), material)
  mesh.name = 'Column'
  mesh.renderOrder = 1

  function draw(height, strength, time) {
    mesh.scale.y = height
    Object.entries({ height, strength, seconds: time }).forEach(([name, value]) => { material.uniforms[name].value = value })
  }
  return { mesh, draw }
}
