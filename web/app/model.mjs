import flows from './flows.json' with { type: 'json' }

export const steps = {
  ready: {
    event: 'Agreement created', role: 'Client', heading: 'Fund the agreement',
    body: 'Approve and deposit 2,400 DUNE to start the seven-day delivery window.',
    primary: 'Fund escrow', next: 'funded'
  },
  funded: {
    event: 'Escrow funded', role: 'Freelancer', heading: 'Submit your work',
    body: 'Record the hash of the sample delivery to start the client’s three-day review.',
    primary: 'Submit work', next: 'submitted',
    secondary: 'Return funds', other: 'refund', timeout: 'late'
  },
  submitted: {
    event: 'Work submitted', role: 'Client', heading: 'Review the delivery',
    body: 'Release the full amount to the freelancer or ask the arbiter to decide the payout.',
    primary: 'Release funds', next: 'approved',
    secondary: 'Open dispute', other: 'disputed', timeout: 'silent'
  },
  disputed: {
    event: 'Dispute opened', role: 'Arbiter', heading: 'Decide the payout',
    body: 'Set the freelancer’s share. The client receives the rest.',
    primary: 'Settle dispute', next: 'award', timeout: 'split'
  }
}
export function activity(key) {
  if (key.startsWith('award')) return 'Arbiter'
  return ({
    ready: 'Client', funded: 'Client · 2,400 DUNE', submitted: 'Freelancer · Delivery v1',
    disputed: 'Client', approved: 'Client', refund: 'Freelancer'
  })[key] ?? 'Deadline settlement'
}
export const endings = {
  approved: ['Delivery approved', 'The client approved the work and released the payment.'],
  refund: ['Funds returned', 'The freelancer returned the full deposit before submitting work.'],
  late: ['Delivery missed', 'No work was submitted within seven days. The client received a full refund.'],
  silent: ['Review expired', 'The client took no action within three days. The freelancer received full payment.'],
  split: ['Arbitration expired', 'The arbiter missed the five-day deadline. Each party received half.'],
  award: ['Dispute resolved', 'The arbiter chose the final allocation.']
}
export const limit = {
  funded: ['Delivery', 'Full refund to client'],
  submitted: ['Review', 'Full payout to freelancer'],
  disputed: ['Arbitration', '50/50 split']
}
export const format = n => n.toLocaleString('en-US')
export const label = key => steps[key]?.event ?? (endings[key] ?? endings.award)[0]
export function snapshot(key) {
  const item = flows[key]
  return { ...item, day: 1 + (item.time - flows.ready.time) / 86400,
    days: (item.deadline - item.time) / 86400 }
}
export function choices(key, percent) {
  const step = steps[key]
  if (!step) return []
  return [step.next === 'award' ? 'award' + percent : step.next, step.other, step.timeout].filter(Boolean)
}
export function move(path, key, percent) {
  if (!Object.hasOwn(flows, key) || !choices(path.at(-1), percent).includes(key)) {
    throw new Error('Invalid escrow transition')
  }
  return [...path, key]
}
