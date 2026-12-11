<script setup>
import { ref, watch } from 'vue'
import { onHide, onUnload, onPullDownRefresh, onShow } from '@dcloudio/uni-app'
import { checkAppAccess } from '@/utils/app-access.js'
import { handleTabShow } from '@/utils/guest-tab.js'
import { customAppearance, customTabBar } from '@/store/appearance.js'
import HomeFirst from './components/home_first.vue'
import HomeSecond from './components/home_second.vue'

import { signedIn, profile, demoMode, requestForUser } from '@/store/session.js'
import { elapsedTime, visitReminderEnabled } from '@/store/app-configuration.js'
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
  if (!visible || !signedIn.value || !visitReminderEnabled.value) return
  const started = revision
  const requestedAt = elapsedTime()
  try {
    let result
    if (demoMode) {
      const sentAt = Date.now()
      const order = listAppointments(profile.value?.user_no).filter(row => ['confirmed','rejected'].includes(bookingStatus(row, sentAt)))
        .sort((a, b) => a.startsAt - b.startsAt)[0]
      if (!order) return
      result = { reminder: { order_no: order.no, text: order.patient.name + '，您预约了' + order.date + ' ' + order.slot + '的' + order.doctor + '。', expires_at: new Date(order.endsAt).toISOString() }, server_time: sentAt }
    } else {
      result = await requestForUser('appointments/reminder', { expectedStatus: 200 })
    }
    if (started !== revision || !result.reminder) return
    const lifetime = Date.parse(result.reminder.expires_at) - result.server_time
    if (!Number.isFinite(lifetime) || lifetime <= 0) return
    // A reply near the end of a visit can expire while the phone is waiting for it.
    const remaining = lifetime - Math.max(0, elapsedTime() - requestedAt)
    if (remaining > 0) {
      reminder.value = result.reminder
      timer = setTimeout(refreshReminder, Math.min(remaining, 2147483647))
    } else {
      timer = setTimeout(refreshReminder, Math.min(lifetime, 1000))
    }
  } catch { /* A failed refresh leaves the reminder hidden. */ }
}
watch([signedIn, () => profile.value?.user_no, visitReminderEnabled], refreshReminder, { flush: 'sync' })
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
  <HomeSecond v-if="customAppearance" :reminder="reminder" />
  <HomeFirst v-else :reminder="reminder" />
  <custom-appearance-tab-bar v-if="customTabBar" current="/pages/index/index" />
</template>
