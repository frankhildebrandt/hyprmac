export default function tinRobot({ THREE, shape, ease }) {
  const { joint, oval, part } = shape
  const rad = THREE.MathUtils.degToRad
  const tin = new THREE.MeshStandardMaterial({ color: '#b9c6cf', roughness: .34, metalness: .7 })
  const dark = new THREE.MeshStandardMaterial({ color: '#2b3440', roughness: .5, metalness: .4 })
  const glow = new THREE.MeshStandardMaterial({ color: '#0a2a30', emissive: '#5df2ff' })
  const rod = (length, radius) => new THREE.CapsuleGeometry(radius, length, 8, 24).translate(0, -length / 2, 0)

  const root = new THREE.Group()
  const hips = joint(root, 'Hips', [0, .5, 0])
  oval(hips, 'Pelvis', dark, [0, 0, 0], [.15, .07, .11])
  const spine = joint(hips, 'Spine', [0, .05, 0])
  part(spine, 'Body', shape.turned([[.42, .06], [.4, .17], [.3, .2], [.1, .17], [0, .1]], .8), tin)
  oval(spine, 'Lamp', glow, [0, .27, .158], [.035, .035, .012])
  const head = joint(spine, 'Head', [0, .44, 0])
  part(head, 'Neck', rod(.05, .05), dark, [0, .04, 0])
  part(head, 'Skull', new THREE.CapsuleGeometry(.13, .16, 12, 40).rotateZ(Math.PI / 2), tin, [0, .16, 0])
  part(head, 'Visor', new THREE.CapsuleGeometry(.085, .15, 12, 40).rotateZ(Math.PI / 2), dark, [0, .16, .058])
  const eyes = [-1, 1].map(side => oval(head, 'Eye', glow, [side * .075, .175, .14], [.026, .034, .012]))
  const mouth = oval(head, 'Mouth', glow, [0, .115, .14], [.05, .006, .008])

  /** side is -1 for the right and 1 for the left half of the figure. */
  function arm(side) {
    const shoulder = joint(spine, 'Shoulder', [side * .215, .33, 0])
    shoulder.rotation.order = 'XZY'
    part(shoulder, 'Upper arm', rod(.19, .04), tin)
    const elbow = joint(shoulder, 'Elbow', [0, -.2, 0])
    part(elbow, 'Forearm', rod(.15, .045), tin)
    oval(elbow, 'Hand', dark, [0, -.22, 0], [.045, .055, .035])
    return ([forward, outward, twist, bend]) => {
      shoulder.rotation.set(-rad(forward), side * rad(twist), side * rad(outward))
      elbow.rotation.x = -rad(bend)
    }
  }

  function leg(side) {
    const hip = joint(hips, 'Hip', [side * .085, 0, 0])
    part(hip, 'Leg', rod(.38, .05), tin)
    oval(hip, 'Shoe', dark, [0, -.45, .03], [.07, .05, .11])
    return ({ phase, stride }) => { hip.rotation.x = side * rad(22) * stride * Math.sin(phase) }
  }
  const [right, left] = [arm(-1), arm(1)], legs = [leg(-1), leg(1)]

  /** What the robot does while nobody needs it. It draws both acts itself. */
  const pastime = {
    wait: [150, 300],
    ways: [
      [{ act: 'scan', seconds: [8, 14] }, { at: [0, 0], act: 'recharge', seconds: [40, 70] }],
      [{ act: 'scan', seconds: [8, 14] }, { act: 'scan', seconds: [8, 14] }],
    ],
    greetings: ['nod'],
  }
  const idle = { time: 0, amount: 0 }
  const during = (act, name) => act?.name === name ? act : idle

  function update({ pose, step, calls }) {
    const [x, y, z] = pose.hips, [open, width] = pose.mouth, [closed] = pose.lids
    const scan = during(step.act, 'scan'), recharge = during(step.act, 'recharge')
    const level = ease(calls.glow, 'level', .6), pulse = .12 + .1 * Math.sin(2 * recharge.time)
    glow.emissiveIntensity = 3.4 * THREE.MathUtils.lerp(level, pulse, recharge.amount)
    hips.position.set(x, .5 + y, z)
    spine.rotation.set(...pose.spine.map(rad))
    head.rotation.set(...pose.head.map(rad))
    head.rotation.x += rad(24) * recharge.amount
    head.rotation.y += rad(60) * scan.amount * Math.sin(1.1 * scan.time)
    right(pose.armR)
    left(pose.armL)
    for (const move of legs) move(step)
    for (const eye of eyes) eye.scale.y = .034 * Math.max(.1, 1 - closed)
    mouth.scale.set(.05 * width, .006 + .03 * open, .008)
  }
  return { root, update, pastime, height: 1.32 }
}
