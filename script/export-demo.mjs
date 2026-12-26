import { execFileSync } from 'node:child_process'
import { readFileSync, writeFileSync } from 'node:fs'
import assert from 'node:assert/strict'

const root = new URL('../', import.meta.url)
const file = new URL('web/app/flows.json', root)
const logs = execFileSync('sh', ['check.sh', '--match-contract', 'DemoTest', '-vv'], {
  cwd: root, encoding: 'utf8', env: { ...process.env, NO_COLOR: '1' }
})
const flows = {}
for (const line of logs.split('\n')) {
  if (!line.trim().startsWith('DEMO|')) continue
  const [, key, stage, held, seller, buyer, deadline, time, hash] = line.trim().split('|')
  assert.match(hash, /^0x[0-9a-f]{64}$/i)
  const units = [held, seller, buyer].map(value => {
    assert.equal(BigInt(value) % (10n ** 18n), 0n)
    return Number(BigInt(value) / (10n ** 18n))
  })
  assert.equal(units.reduce((a,b) => a+b), key === 'ready' ? 0 : 2400)
  flows[key] = { stage: Number(stage), held: units[0], seller: units[1], buyer: units[2],
    time: Number(time), deadline: Number(deadline), hash: BigInt(hash) === 0n ? null : hash }
}
assert.equal(Object.keys(flows).length, 30)
const json = JSON.stringify(flows, null, 2) + '\n'
if (process.argv.includes('--check')) assert.equal(readFileSync(file, 'utf8'), json, 'Run node script/export-demo.mjs')
else writeFileSync(file, json)
console.log('Verified 30 Foundry snapshots')
