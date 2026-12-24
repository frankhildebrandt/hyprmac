import assert from 'node:assert/strict'
import { readFile } from 'node:fs/promises'
import { test } from 'node:test'
import { loader } from '../src/addon/loader.mjs'
import { roomItem } from '../src/addon/room-item.mjs'

for (const folder of ['Docs', 'site/docs/en']) {
  test(folder + ' loads a room projector that follows the room clock without adding lights', async () => {
    const guide = await readFile(new URL('../../' + folder + '/AvatarAddons.md', import.meta.url), 'utf8')
    const module = guide.match(/```js\n(export default function room\([\s\S]*?)```/)[1]
    const source = 'data:text/javascript,' + encodeURIComponent(module)
    const room = roomItem(await loader().create(source), source, assert.fail)
    assert.ok(room.projector.model)
    assert.ok(!room.root.getObjectByProperty('isLight', true))
    room.update({}, Math.PI / 2)
    assert.equal(room.projector.color.getHex(), 0xff9944)
    room.update({}, 3 * Math.PI / 2)
    assert.equal(room.projector.color.getHex(), 0x49efff)
    room.release()
  })
}
