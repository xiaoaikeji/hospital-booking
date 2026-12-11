<script setup>
import { appearanceClass } from '@/store/appearance.js'
import { computed, ref } from 'vue'
import { onLoad, onShow } from '@dcloudio/uni-app'
import { clinics } from '@/mock/clinics.js'
import { canOpenBooking } from '@/utils/booking-navigation.js'
import { scheduleMessage, shiftLabels, useBookingCalendar } from './booking-calendar.js'
import DateStrip from './components/date_strip.vue'
import DoctorCard from './components/doctor_card.vue'
import { bookingDepartments, bookingDiseases, directoryDemoMode } from '@/store/booking-directory.js'
import { checkAppAccess } from '@/utils/app-access.js'

const clinic = ref(null)
const departmentId = ref('')
const diseaseId = ref('')
const diseases = computed(() => [{ id: '', name: '全部病种' },
  ...bookingDiseases.value.filter(entry => entry.parent_id === departmentId.value)])
const diseaseIndex = computed(() => diseases.value.findIndex(entry => entry.id === diseaseId.value))
function selectDisease(event) {
  diseaseId.value = diseases.value[Number(event.detail.value)]?.id || ''
}
const ready = ref(false)
const fromDemo = computed(() => directoryDemoMode || !departmentId.value)
const { schedule, selectedDay, scheduledDoctors, loadDay, refresh, now } = useBookingCalendar(() => fromDemo.value)
const department = computed(() => departmentId.value && bookingDepartments.value.find(entry => entry.id === departmentId.value))
const title = computed(() => departmentId.value ? department.value?.name || '科室医生' : clinic.value?.name || '耳鼻喉科')
const visibleDoctors = computed(() => {
  if (!ready.value) return []
  if (fromDemo.value) return scheduledDoctors.value
  if (!department.value || diseaseIndex.value < 0) return []
  return scheduledDoctors.value.filter(doctor => doctor.department_ids.includes(departmentId.value) &&
    (!diseaseId.value || doctor.disease_ids?.includes(diseaseId.value)))
})

onLoad(async options => {
  departmentId.value = options.department_id || ''
  diseaseId.value = options.disease_id || ''
  if (!await canOpenBooking('schedule', options)) return
  clinic.value = clinics.find(item => item.icon === options.clinic)
  refresh()
  ready.value = true
})
onShow(() => {
  refresh()
  if (ready.value && !fromDemo.value) checkAppAccess()
})
</script>

<template>
  <view class="schedule-page" :class="appearanceClass">
    <view class="schedule-header">
      <custom-page-header :title="title" back />
      <picker v-if="!fromDemo && (diseases.length > 1 || diseaseId)" :range="diseases" range-key="name"
        :value="Math.max(0, diseaseIndex)" @change="selectDisease">
        <view class="disease-filter" aria-role="button">病种 · {{ diseases[diseaseIndex]?.name || '该病种已停用' }} ›</view>
      </picker>
      <DateStrip :schedule="schedule" :selected="selectedDay?.date" compact @select="loadDay" />
    </view>
    <view class="schedule-results">
      <DoctorCard v-for="doctor in visibleDoctors" :key="doctor.id"
        :doctor="doctor" :date="selectedDay?.date || ''" :department="!clinic && !departmentId"
        :department-id="departmentId" :disease-id="diseaseId" :demo="fromDemo" :shifts="shiftLabels(selectedDay, doctor.id, now)" />
      <view v-if="ready && !visibleDoctors.length" class="empty-results" role="status">
        {{ fromDemo ? '当日暂无排班' : (schedule.length && !department ? '暂无该科室信息' : scheduleMessage) }}
      </view>
    </view>
  </view>
</template>

<style scoped>
.schedule-page { min-height: 100vh; display: flex; flex-direction: column; color: #101010; }
.schedule-header { position: sticky; z-index: 1; top: 0; background: #fff; }
.disease-filter { padding: 16rpx 32rpx; font-size: 28rpx; color: #376881; }
.schedule-results { flex: 1; padding: 12rpx 32rpx 32rpx; background: linear-gradient(180deg,#a4cff1,#f4f4f6 69%); }
.empty-results { padding: 64rpx 24rpx; text-align: center; color: #536777; font-size: 26rpx; }
.appearance-themed .schedule-results { background: var(--appearance-background); }
.appearance-themed .disease-filter { color: var(--appearance-accent); }
</style>
