/** One receiver uses the exact three.js spot attenuation and the actors' live shadow maps. */
import { Mesh, PlaneGeometry, ShaderMaterial, UniformsLib, UniformsUtils } from 'three'

const vertexShader = `
  #include <common>
  #include <shadowmap_pars_vertex>
  varying vec3 vPoint;
  void main() {
    vec3 transformedNormal = normalMatrix * normal;
    vec4 worldPosition = modelMatrix * vec4(position, 1.);
    #include <shadowmap_vertex>
    vPoint = (viewMatrix * worldPosition).xyz;
    gl_Position = projectionMatrix * vec4(vPoint, 1.);
  }`

const fragmentShader = `
  #include <common>
  #include <packing>
  #include <bsdfs>
  #include <lights_pars_begin>
  #include <shadowmap_pars_fragment>
  varying vec3 vPoint;
  uniform vec3 backdrop;

  void main() {
    vec3 sum = vec3(0.), source = vec3(0.);
    vec3 up = viewMatrix[1].xyz;
    IncidentLight ray;
    #if defined(USE_SHADOWMAP) && NUM_SPOT_LIGHT_SHADOWS > 0
      SpotLightShadow mask;
    #endif
    #pragma unroll_loop_start
    for ( int i = 0; i < NUM_SPOT_LIGHTS; i ++ ) {
      getSpotLightInfo(spotLights[i], vPoint, ray);
      if (ray.visible) {
        source += ray.color * max(0., dot(ray.direction, up));
        #if defined(USE_SHADOWMAP) && UNROLLED_LOOP_INDEX < NUM_SPOT_LIGHT_SHADOWS
          mask = spotLightShadows[i];
          ray.color *= getShadow(spotShadowMap[i], mask.shadowMapSize, mask.shadowIntensity, mask.shadowBias,
            mask.shadowRadius * 2.27, vSpotLightCoord[i]);
        #endif
        sum += ray.color * max(0., dot(ray.direction, up));
      }
    }
    #pragma unroll_loop_end
    float strength = max3(source);
    if (strength < .0001) discard;
    vec3 tint = sum / strength;
    tint += .32 * backdrop * (1. - max3(tint));
    gl_FragColor = vec4(tint, .87 * (1. - exp(-.144 * strength)));
    #include <colorspace_fragment>
  }`

export function pools(parent, backdrop) {
  const material = new ShaderMaterial({
    uniforms: { ...UniformsUtils.clone(UniformsLib.lights), backdrop: { value: backdrop } },
    lights: true, transparent: true, depthWrite: false, toneMapped: false,
    vertexShader, fragmentShader,
  })
  const floor = new Mesh(new PlaneGeometry(400, 400), material)
  floor.name = 'SpotFloor'
  floor.rotation.x = -Math.PI / 2
  floor.receiveShadow = true
  floor.renderOrder = -2
  floor.position.y = -.001
  parent.add(floor)
  return floor
}
