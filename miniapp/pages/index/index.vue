<script setup>
import { ref, watch } from 'vue'
import { onHide, onUnload, onPullDownRefresh, onShow } from '@dcloudio/uni-app'
import { checkAppAccess } from '@/utils/app-access.js'
import { handleTabShow } from '@/utils/guest-tab.js'
import HomeFirst from './components/home_first.vue'

import { signedIn, profile, demoMode, requestForUser } from '@/store/session.js'
import { listAppointments, bookingStatus } from '@/mock/appointments.js'

const reminder = ref(null)
let revision = 0
let timer
let visible = false
function clearReminder() {
  revision++
  clearTimeout(timer)
  reminder.value = null
}
async function refreshReminder() {
  clearReminder()
  if (!visible || !signedIn.value) return
  const started = revision
  const sentAt = Date.now()
  try {
    let result
    if (demoMode) {
      const order = listAppointments(profile.value?.user_no).filter(row => ['confirmed','rejected'].includes(bookingStatus(row, sentAt)))
        .sort((a, b) => a.startsAt - b.startsAt)[0]
      if (!order) return
      result = { reminder: { order_no: order.no, text: order.patient.name + '，您预约了' + order.date + ' ' + order.slot + '的' + order.doctor + '。', expires_at: new Date(order.endsAt).toISOString() }, server_time: sentAt }
    } else {
      result = await requestForUser('appointments/reminder', { expectedStatus: 200 })
    }
    if (started !== revision || !result.reminder) return
    const remaining = Date.parse(result.reminder.expires_at) - result.server_time
    if (remaining > 0) {
      reminder.value = result.reminder
      timer = setTimeout(refreshReminder, Math.min(remaining, 2147483647))
    }
  } catch { /* A failed refresh leaves the reminder hidden. */ }
}
watch([signedIn, () => profile.value?.user_no], refreshReminder, { flush: 'sync' })
function hide() {
  visible = false
  clearReminder()
}
onHide(hide)
onUnload(hide)

onShow(() => {
  visible = true
  refreshReminder()
  handleTabShow('/pages/index/index')
  checkAppAccess()
})

onPullDownRefresh(async () => {
  try {
    await Promise.all([checkAppAccess(), refreshReminder()])
  } finally {
    uni.stopPullDownRefresh()
  }
})
</script>

<template>
  <HomeFirst :reminder="reminder" />
</template>
