import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { test } from 'node:test'
import { runInNewContext } from 'node:vm'

const page = readFileSync(new URL('../pages/index/index.vue', import.meta.url), 'utf8')
const setup = page.match(/<script setup>([\s\S]*?)<\/script>/)[1].replace(/^import .*$/gm, '')

test('a reply arriving after the visit ends gives way to the next reminder', async () => {
  const end = Date.parse('2030-05-06T09:30:00+08:00')
  let elapsed = 0
  let timer
  let respond
  const reminder = runInNewContext(setup + '\nvisible = true; ({ refreshReminder, reminder })', {
    ref: value => ({ value }), signedIn: { value: true }, profile: { value: null }, demoMode: false,
    visitReminderEnabled: { value: true },
    elapsedTime: () => elapsed,
    requestForUser: () => new Promise(resolve => { respond = resolve }),
    setTimeout: (callback, delay) => { timer = { callback, delay } }, clearTimeout() {},
    watch() {}, onShow() {}, onHide() {}, onUnload() {}, onPullDownRefresh() {},
  })
  const pending = reminder.refreshReminder()
  elapsed += 2000
  respond({ server_time: end - 1000, reminder: { order_no: 'first', expires_at: new Date(end).toISOString() } })
  await pending
  assert.equal(reminder.reminder.value, null)
  assert.ok(timer.delay <= 1000)
  elapsed += timer.delay
  const retry = timer.callback()
  respond({ server_time: end + 2000, reminder: { order_no: 'second', expires_at: new Date(end + 1800000).toISOString() } })
  await retry
  assert.equal(reminder.reminder.value.order_no, 'second')
  assert.equal(timer.delay, 1798000)
})

test('turning off the home reminder discards an in-flight reply and skips new requests', async () => {
  const visitReminderEnabled = { value: true }
  let requests = 0
  let respond
  let refreshSettings
  const home = runInNewContext(setup + '\nvisible = true; ({ refreshReminder, reminder })', {
    ref: value => ({ value }), signedIn: { value: true }, profile: { value: null }, demoMode: false,
    visitReminderEnabled, elapsedTime: () => 0,
    requestForUser: () => {
      requests++
      return new Promise(resolve => { respond = resolve })
    },
    watch(sources, callback) { if (sources.includes(visitReminderEnabled)) refreshSettings = callback },
    clearTimeout() {}, onShow() {}, onHide() {}, onUnload() {}, onPullDownRefresh() {},
  })
  const pending = home.refreshReminder()
  visitReminderEnabled.value = false
  await refreshSettings()
  respond({ server_time: 0, reminder: { order_no: 'first', expires_at: new Date(1000).toISOString() } })
  await pending
  assert.equal(home.reminder.value, null)
  assert.equal(requests, 1)
})

test('load more sends the last displayed order to the patient records API', async () => {
  const source = file => readFileSync(new URL(file, import.meta.url), 'utf8')
    .replace(/^import .*$/gm, '').replace(/^export /gm, '')
  const api = source('../request/appointments.js')
  const list = source('../pages/ucenter/appointment-records.js')
  const boundary = '300506000002'
  const oldest = '20300506000000000001'
  const requests = []
  const records = runInNewContext(api + '\n' + list + '\nuseAppointmentRecords()', {
    ref: value => ({ value }), signedIn: { value: true }, demoMode: false, profile: { value: null },
    watch() {}, onShow() {}, onHide() {}, onUnload() {}, clearTimeout() {},
    async requestForUser(path, { data }) {
      requests.push([path, data.page, data.before])
      return { appointments: [{ order_no: data.page === 1 ? boundary : oldest, status_label: '已完成' }], has_more: data.page === 1 }
    },
  })
  await records.refresh()
  await records.more()
  assert.deepEqual(requests, [['appointments', 1, undefined], ['appointments', 2, boundary]])
  assert.deepEqual(Array.from(records.records.value, row => row.no), [boundary, oldest])
  assert.equal(records.hasMore.value, false)
})
