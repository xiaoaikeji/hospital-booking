<script setup>
import { appearanceClass } from '@/store/appearance.js'
import { computed, ref } from 'vue'
import { onLoad, onShow } from '@dcloudio/uni-app'
import { directoryDemoMode, findBookingDoctor } from '@/store/booking-directory.js'
import { canOpenBooking, openBooking } from '@/utils/booking-navigation.js'
import { checkAppAccess } from '@/utils/app-access.js'
import { nextBookableSlot, scheduleMessage, useBookingCalendar } from './booking-calendar.js'

const bookingParams = ref(null)
const fromDemo = computed(() => directoryDemoMode || bookingParams.value?.demo === '1')
const doctor = computed(() => bookingParams.value && findBookingDoctor(bookingParams.value.id, fromDemo.value))
const { schedule, now } = useBookingCalendar(() => fromDemo.value)
const nextShiftText = computed(() => {
  if (!doctor.value || fromDemo.value) return ''
  if (!schedule.value.length) return scheduleMessage.value
  const next = nextBookableSlot(schedule.value, doctor.value.id, now.value)
  if (!next) return '暂无可约时段'

  const { day, slot } = next
  const remaining = slot.remaining == null ? '' : ` · 剩 ${slot.remaining} 号`
  const label = slot.timed ? ` ${slot.label}` : slot.label
  return day.weekday + label + remaining
})

onLoad(async options => {
  if (!await canOpenBooking('doctor', options)) return
  bookingParams.value = options
})
onShow(() => {
  if (bookingParams.value && !fromDemo.value) checkAppAccess()
})

function book() {
  openBooking('form', bookingParams.value)
}
</script>

<template>
  <view class="profile" :class="appearanceClass">
    <view class="header"><custom-page-header title="医生主页" back /></view>
    <view v-if="doctor" class="profile-content">
      <view class="profile-card" aria-role="link" :aria-label="'预约' + doctor.name" @tap="book">
        <view class="identity">
          <view class="summary">
            <image class="portrait" :src="doctor.portrait" mode="aspectFill" />
            <view class="credentials">
              <view class="name-line"><text>{{ doctor.name }}</text><text v-if="doctor.title" class="rank">{{ doctor.title }}</text></view>
              <text v-for="line in doctor.credentials" :key="line" class="credential">{{ line }}</text>
            </view>
          </view>
          <view v-if="fromDemo" class="visits">接诊量: <text>{{ doctor.visits }}</text></view>
        </view>
        <view v-if="nextShiftText" class="next-shift">
          <text class="next-shift-label">最近可约</text><text class="next-shift-value">{{ nextShiftText }}</text>
        </view>
        <view class="details">
          <view v-if="doctor.introduction" class="section-title">专业擅长</view>
          <view v-if="doctor.introduction" class="description">{{ doctor.introduction }}</view>
          <view v-if="doctor.biography" class="section-title">个人简介</view>
          <view v-if="doctor.biography" class="description">{{ doctor.biography }}</view>
          <view v-if="!fromDemo" class="section-title">挂号费</view>
          <view v-if="!fromDemo" class="description">{{ doctor.fee }} 元</view>
        </view>
      </view>
      <hospital-consultation>
        <view class="consult-entry" hover-class="consult-pressed">在线咨询<view class="chevron" aria-hidden="true" /></view>
      </hospital-consultation>
      <button class="book" hover-class="none" @tap="book">立即预约</button>
    </view>
    <view v-else class="unavailable">暂无该医生信息</view>
  </view>
</template>

<style scoped>
.profile { min-height: 100vh; display: flex; flex-direction: column; color: #111; }
.consult-entry { display: flex; align-items: center; justify-content: space-between; box-sizing: border-box; min-height: max(92rpx, 48px); margin-top: 20rpx; padding: 16rpx 32rpx; border-radius: 18rpx; background: #fff; color: #111; font-size: max(30rpx, 16px); line-height: 40rpx; }
.consult-pressed { background: #f1f7fa; }
.chevron { width: 12rpx; height: 12rpx; border-top: 2rpx solid #326b94; border-right: 2rpx solid #326b94; transform: rotate(45deg); }
.header { position: sticky; z-index: 1; top: 0; background: #f8f8f8; }
.profile-content { flex: 1; padding: 32rpx 32rpx calc(174rpx + env(safe-area-inset-bottom)); background: linear-gradient(180deg,#b0d5f3,#f4f4f6 70%); }
.profile-card { overflow: hidden; border-radius: 18rpx; background: #f8f8f8; }
.identity { padding: 22rpx 18rpx; background: linear-gradient(90deg,#f8f9fa,#a2ccef); }
.summary { display: flex; align-items: center; gap: 22rpx; margin: 0 4rpx; }
.portrait { flex: none; width: 160rpx; height: 160rpx; border-radius: 50%; }
.credentials { min-width: 0; }
.name-line { display: flex; align-items: center; gap: 18rpx; font-size: 36rpx; margin-bottom: 10rpx; }
.rank { padding: 0 11rpx; border-radius: 8rpx; background: #f7efdf; color: #896a49; font-size: 24rpx; line-height: 40rpx; }
.credential { display: block; font-size: 24rpx; line-height: 34rpx; color: #606971; }
.visits { margin-top: 20rpx; border-radius: 8rpx; text-align: center; background: rgba(255,255,255,.62); font-size: 23rpx; line-height: 56rpx; }
.visits text { color: #dfa747; font-weight: 600; }
.details { padding: 30rpx 32rpx 62rpx; }
.section-title { display: flex; align-items: center; gap: 18rpx; margin: 34rpx 0 24rpx; color: #64a8d8; font-size: 28rpx; line-height: 42rpx; }
.section-title::before { content: ''; box-sizing: border-box; width: 34rpx; height: 34rpx; border: 5rpx solid #62a9df; border-radius: 50%; }
.description { color: #666; font-size: 24rpx; line-height: 46rpx; }
.next-shift { display: flex; align-items: baseline; justify-content: space-between; gap: 20rpx; padding: 18rpx 32rpx; background: #edf6fc; font-size: max(28rpx, 15px); line-height: 1.55; }
.next-shift-label { flex: none; color: #555; }
.next-shift-value { min-width: 0; color: #234c65; font-weight: 600; text-align: right; overflow-wrap: anywhere; }
.book { position: fixed; left: 52rpx; right: 52rpx; bottom: calc(50rpx + env(safe-area-inset-bottom)); border-radius: 16rpx; color: #fff; background: #5da6e6; font-size: 26rpx; line-height: 68rpx; }
.book::after { border: 0; }
.unavailable { padding: 40rpx; text-align: center; color: #888; }
.appearance-themed .profile-content { background: var(--appearance-background); }
.appearance-themed .profile-card { border-radius: var(--appearance-radius); background: #fff; }
.appearance-themed .identity { background: linear-gradient(90deg, #fff, var(--appearance-tint)); }
.appearance-themed .book { background: var(--appearance-action); }
.appearance-c .header { background: #fff; }
.appearance-c .section-title, .appearance-c .chevron { color: var(--appearance-accent); }
.appearance-c .next-shift { background: #f4efe1; }
</style>
