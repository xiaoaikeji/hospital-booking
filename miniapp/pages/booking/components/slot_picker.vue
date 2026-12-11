<script setup>
import { appearanceClass, thirdAppearance } from '@/store/appearance.js'
import { computed, ref, watch } from 'vue'
import { getAvailableSlots } from '@/mock/appointments.js'
import { getBookingSlots } from '@/mock/booking-schedule.js'
import { bookingNow } from '@/store/app-configuration.js'
import { demoMode } from '@/store/session.js'
import { bookingShifts, bookingSlotKey, bookingSlots, shiftBookable, shiftClosed, shiftSlots } from '../booking-calendar.js'

const props = defineProps({
  schedule: { type: Array, required: true },
  doctorId: { type: [Number, String], required: true },
  date: { type: String, required: true },
  selectedSlot: { type: Object, default: null },
  now: { type: Number, required: true },
  demo: Boolean,
})
const emit = defineEmits(['cancel', 'confirm'])
const onlyBookable = ref(false)
const selectedDate = ref(props.date)
const visibleDays = computed(() => onlyBookable.value
  ? props.schedule.filter(day => slotsForDay(day).some(item => shiftBookable(item, props.now)))
  : props.schedule)
const day = computed(() => visibleDays.value.find(item => item.date === selectedDate.value) || visibleDays.value[0])
const sections = computed(() => {
  const shifts = props.demo ? [] : bookingShifts(day.value, props.doctorId)
  if (shifts.some(shift => shift.slots)) {
    return shifts.map(shift => ({
      key: shift.time_slot, title: shift.slots && shift.label,
      summary: shift.slots && shiftSummary(shift), slots: shiftSlots(shift),
    }))
  }
  const options = slotsForDay(day.value)
  return options.length ? [{ key: 'day', slots: options }] : []
})
const slots = computed(() => sections.value.flatMap(section => section.slots))
const choice = ref(props.selectedSlot ? bookingSlotKey(props.selectedSlot) : '')
const chosenSlot = computed(() => slots.value.find(item => bookingSlotKey(item) === choice.value))
const canConfirmAt = now => day.value?.date === selectedDate.value && !!chosenSlot.value && shiftBookable(chosenSlot.value, now)
const canConfirm = computed(() => canConfirmAt(props.now))
const scrollAnchor = ref(day.value ? 'day-' + day.value.date : '')

watch([day, canConfirm], ([activeDay, bookable]) => {
  if (!bookable) choice.value = ''
  const activeDate = activeDay?.date || ''
  if (selectedDate.value !== activeDate) {
    selectedDate.value = activeDate
    scrollAnchor.value = activeDate ? 'day-' + activeDate : ''
  }
})

function slotsForDay(day) {
  if (!day) return []
  if (!props.demo) return bookingSlots(day, props.doctorId)
  return demoMode ? getAvailableSlots(day, props.doctorId) : getBookingSlots(day, props.doctorId)
}

function selectDay(item) {
  if (day.value?.date === item.date) return
  selectedDate.value = item.date
  choice.value = ''
}

function selectSlot(item) {
  if (shiftBookable(item, bookingNow())) choice.value = bookingSlotKey(item)
}

function shiftSummary(shift) {
  const next = shift.slots.find(slot => !shiftClosed(slot, props.now))
  const status = next ? `当前可约 ${next.shift_available} 号` : '已截止'
  return `共 ${shift.total} 号 · ${status}`
}

function shiftText(item) {
  const parts = [item.label]
  if (item.total != null) parts.push(`共 ${item.total} 号`)
  const status = slotStatus(item)
  if (status) parts.push(status)
  return parts.join(' · ')
}

function slotStatus(item) {
  if (shiftClosed(item, props.now)) return '已截止'
  if (item.remaining === 0) return '已满'
  if (item.remaining != null) return `${item.timed ? '余' : '剩'} ${item.remaining} 号`
  return ''
}

function confirm() {
  if (canConfirmAt(bookingNow())) emit('confirm', { doctorId: props.doctorId, date: day.value.date, slot: chosenSlot.value })
}
</script>

<template>
  <view class="backdrop" :class="appearanceClass">
    <view class="dismiss-area" @tap="$emit('cancel')" @touchmove.stop.prevent />
    <view class="slot-sheet" aria-role="dialog" aria-label="选择预约时段">
      <view class="sheet-heading">
        <view class="sheet-title">预约</view>
        <checkbox-group @change="onlyBookable = !!$event.detail.value.length">
          <label class="only-bookable"><checkbox class="filter-check" value="bookable" :checked="onlyBookable" color="#2877b7" />只看有号</label>
        </checkbox-group>
      </view>
      <view v-if="demo" class="sheet-note">为了更好的服务，请提前一天预约</view>
      <scroll-view v-if="visibleDays.length" scroll-x class="day-strip" :scroll-into-view="scrollAnchor" :show-scrollbar="false">
        <view class="days">
          <view v-for="item in visibleDays" :id="'day-' + item.date" :key="item.date" class="day"
            :class="{ active: item.date === day.date }" @tap="selectDay(item)">
            <text>{{ item.weekday }}</text><text class="day-date">{{ item.label }}</text>
          </view>
        </view>
      </scroll-view>
      <scroll-view scroll-y class="slots-scroll">
        <view v-for="section in sections" :key="section.key" class="slot-section">
          <view v-if="section.title" class="shift-heading">
            <text class="shift-name">{{ section.title }}</text><text>{{ section.summary }}</text>
          </view>
          <view v-if="section.slots.length" class="slots">
            <button v-for="item in section.slots" :key="bookingSlotKey(item)" class="slot"
              :class="{ 'shift-slot': !demo && !item.timed, chosen: canConfirm && bookingSlotKey(item) === choice, full: !shiftBookable(item, now) }"
              :aria-pressed="canConfirm && bookingSlotKey(item) === choice" :aria-label="shiftText(item)"
              :disabled="!shiftBookable(item, now)" @tap="selectSlot(item)">
              <view class="slot-main">
                <text>{{ item.label }}</text>
                <text v-if="!demo && !item.timed && item.total != null" class="shift-total">共 {{ item.total }} 号</text>
              </view>
              <view class="remaining">
                <view v-if="canConfirm && bookingSlotKey(item) === choice" class="choice-mark" aria-hidden="true" />
                <text>{{ demo ? `余号：${item.remaining}` : slotStatus(item) }}</text>
              </view>
            </button>
          </view>
        </view>
        <view v-if="onlyBookable && !visibleDays.length" class="sheet-note" role="status">暂无可约日期</view>
        <view v-else-if="!demo && !slots.length" class="sheet-note" role="status">当日暂无排班</view>
      </scroll-view>
      <view class="sheet-actions">
        <button class="cancel" @tap="$emit('cancel')">取消</button>
        <button class="confirm" :class="{ disabled: !canConfirm }" :disabled="!canConfirm" @tap="confirm">
          {{ thirdAppearance && !canConfirm ? '请选择时段' : '确定' }}<text v-if="canConfirm"> ({{ day.label }} {{ chosenSlot.label }})</text>
        </button>
      </view>
    </view>
  </view>
</template>

<style scoped>
.backdrop { position: fixed; inset: 0; z-index: 3; display: flex; align-items: flex-end; background: rgba(0,0,0,.40); }
.dismiss-area { position: absolute; inset: 0; }
.slot-sheet { position: relative; display: flex; flex-direction: column; box-sizing: border-box; width: 100%; height: min(1184rpx, 82vh); padding-bottom: env(safe-area-inset-bottom); background: #fff; animation: sheet-in .22s ease-out; }
.sheet-heading { display: flex; align-items: center; justify-content: space-between; margin: 10rpx 30rpx 0; }
.sheet-title { font-size: max(32rpx, 17px); font-weight: 600; line-height: 42rpx; }
.only-bookable { display: flex; align-items: center; min-height: max(88rpx, 48px); color: #333; font-size: max(28rpx, 15px); line-height: 40rpx; }
.filter-check { transform: scale(.75); }
.sheet-note { margin: 0 30rpx; font-size: max(28rpx, 15px); line-height: 1.5; }
.day-strip { flex: none; margin-top: 18rpx; white-space: nowrap; }
.days { display: inline-flex; vertical-align: top; }
.day { box-sizing: border-box; display: flex; flex-direction: column; align-items: center; justify-content: center; width: 112rpx; height: 120rpx; border-bottom: 5rpx solid transparent; font-size: 26rpx; line-height: 38rpx; }
.day.active { border-color: #5fa8e3; }
.day-date { font-size: 22rpx; line-height: 32rpx; }
.slots-scroll { flex: 1; height: 0; min-height: 0; }
.slot-section { padding: 26rpx 30rpx 14rpx; }
.shift-heading { display: flex; flex-wrap: wrap; align-items: baseline; gap: 4rpx 16rpx; margin-bottom: 16rpx; color: #555; font-size: max(28rpx, 15px); line-height: 1.5; }
.shift-name { color: #111; font-size: max(30rpx, 16px); font-weight: 600; }
.slots { display: grid; grid-template-columns: repeat(3,minmax(0,1fr)); gap: 14rpx; }
@media (max-width: 350px) {
  .slots { grid-template-columns: repeat(2,minmax(0,1fr)); }
}
.slot { display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 4rpx; box-sizing: border-box; width: 100%; min-height: max(110rpx, 48px); margin: 0; padding: 12rpx 4rpx; border: 1rpx solid #dedfeb; border-radius: 8rpx; background: #f2f2fc; color: #234c65; font-size: max(28rpx, 15px); line-height: 1.4; overflow-wrap: anywhere; }
.remaining { display: flex; justify-content: center; align-items: center; gap: 8rpx; min-width: 0; color: #326b94; font-size: max(27rpx, 14px); }
.slot-main { min-width: 0; font-weight: 600; }
.slot.shift-slot { grid-column: 1 / -1; flex-direction: row; justify-content: space-between; gap: 16rpx; padding: 20rpx 24rpx; }
.shift-slot .slot-main { display: flex; flex-wrap: wrap; align-items: baseline; gap: 4rpx 16rpx; font-size: max(30rpx, 16px); text-align: left; }
.shift-total { color: #555; font-size: max(28rpx, 15px); font-weight: 400; }
.slot.full { background: #f6f6f6; border-color: #eee; color: #666; }
.slot.full .remaining { color: #666; }
.slot.full .slot-main { font-weight: 400; }
.slot.chosen { background: #2877b7; border-color: #2877b7; color: #fff; }
.chosen .remaining, .chosen .shift-total { color: #fff; }
.choice-mark { flex: none; width: 7rpx; height: 14rpx; margin-top: -4rpx; border: solid currentColor; border-width: 0 3rpx 3rpx 0; transform: rotate(45deg); }
.sheet-actions { display: flex; }
.sheet-actions .cancel, .sheet-actions .confirm { display: flex; align-items: center; justify-content: center; min-height: max(84rpx, 48px); margin: 0; border-radius: 0; font-size: max(30rpx, 16px); line-height: 1.5; }
.cancel { width: 158rpx; background: #fff; color: #111; }
.confirm { flex: 1; gap: 6rpx; padding: 0 8rpx; background: #2877b7; color: #fff; }
.confirm.disabled { background: #e9e9e9; color: #606060; }
.slot::after, .confirm::after, .cancel::after { border: 0; }
@keyframes sheet-in { from { transform: translateY(100%); } to { transform: translateY(0); } }
.appearance-themed .slot-sheet { border-radius: 28rpx 28rpx 0 0; }
.appearance-themed .day.active { border-color: var(--appearance-accent); color: var(--appearance-accent); }
.appearance-themed .slot.chosen, .appearance-themed .confirm:not([disabled]) { background: var(--appearance-action); border-color: var(--appearance-action); }
.appearance-c .slot:not(.chosen):not(.full) { color: #51472f; background: #f6f2e8; border-color: #e8dfc9; }
.appearance-c .slot:not(.chosen):not(.full) .remaining { color: var(--appearance-accent); }
.appearance-c .confirm.disabled { background: #e4dbbf; color: #685b38; }
</style>
