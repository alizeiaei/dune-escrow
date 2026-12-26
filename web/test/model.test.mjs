import { test } from 'node:test'
import assert from 'node:assert/strict'
import { move, choices, snapshot } from '../app/model.mjs'

const funded = move(['ready'], 'funded')
const submitted = move(funded, 'submitted')
const disputed = move(submitted, 'disputed')

function settle(path, outcome, expected, percent) {
  const end = move(path, outcome, percent).at(-1)
  const {held, seller, buyer, stage} = snapshot(end)
  assert.deepEqual([held, seller, buyer, stage], [0, expected, 2400-expected, 4])
  assert.deepEqual(choices(end, percent), [])
}

test('voluntary settlements', () => {
  settle(funded, 'refund', 0)
  settle(submitted, 'approved', 2400)
})
test('all slider positions conserve the full deposit', () => {
  for (let pct=0; pct<=100; pct+=5) settle(disputed, 'award'+pct, 24*pct, pct)
})
test('timeouts use the contract clock and correct allocation', () => {
  for (const [path, days, end, amount] of [
    [funded, 7, 'late', 0], [submitted, 3, 'silent', 2400], [disputed, 5, 'split', 1200]
  ]) {
    const current = snapshot(path.at(-1))
    assert.equal(current.days, days)
    assert.equal(current.deadline, snapshot(end).time)
    settle(path, end, amount)
  }
})
test('prevents unavailable actions', () => {
  assert.throws(() => move(funded, 'approved'))
  assert.throws(() => move(disputed, 'award110', 110))
  assert.throws(() => move(disputed, 'award50', 25))
  assert.throws(() => move([...submitted, 'approved'], 'disputed'))
})
