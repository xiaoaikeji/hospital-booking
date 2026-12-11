<script setup>
import { appearanceClass, customAppearance } from '@/store/appearance.js'
import { openBooking } from '@/utils/booking-navigation.js'

const props = defineProps({
  doctor: { type: Object, required: true },
  date: { type: String, default: '' },
  department: Boolean,
  diseaseId: { type: String, default: '' },
  departmentId: { type: String, default: '' },
  demo: Boolean,
  unscheduled: Boolean,
  shifts: { type: Array, default: () => [] },
})

function open(target) {
  openBooking(target, { id: props.doctor.id, date: props.date, department: props.department,
    department_id: props.departmentId, disease_id: props.diseaseId, demo: props.demo })
}
</script>

<template>
  <view class="doctor-card" :class="appearanceClass"
    aria-role="link" :aria-label="doctor.name + '的医生主页'" @tap="open('doctor')">
    <view class="doctor-summary">
      <image class="doctor-portrait" :src="doctor.portrait" mode="aspectFill" :aria-label="doctor.name" />
      <view class="doctor-text">
        <view class="doctor-heading">
          <text class="doctor-name">{{ doctor.name }}</text>
          <text v-if="doctor.title" class="doctor-rank">{{ doctor.title }}</text>
        </view>
        <text v-for="line in doctor.credentials" :key="line" class="credential">{{ line }}</text>
        <text v-if="customAppearance && doctor.biography" class="credential biography">{{ doctor.biography }}</text>
        <text v-if="unscheduled" class="credential">当日暂无排班</text>
        <text v-else-if="shifts.length" class="credential">出诊：{{ shifts.join('、') }}</text>
      </view>
      <view v-if="!unscheduled" class="booking-action" aria-role="button" :aria-label="'预约' + doctor.name" @tap.stop="open('form')">预约</view>
    </view>
    <view v-if="doctor.introduction" class="specialty">
      <view class="specialty-summary"><text class="specialty-label">【擅长】</text>：{{ doctor.introduction }}</view>
      <view class="specialty-arrow" />
    </view>
  </view>
</template>

<style scoped>
.doctor-card { position: relative; margin-top: 20rpx; padding: 22rpx 22rpx 24rpx; border-radius: 18rpx; background: #fff; }
.doctor-summary { display: flex; align-items: flex-start; gap: 20rpx; }
.doctor-portrait { flex: none; width: 120rpx; height: 120rpx; border-radius: 50%; }
.doctor-text { min-width: 0; flex: 1; }
.doctor-heading { display: flex; align-items: center; flex-wrap: wrap; gap: 18rpx; padding-right: 102rpx; min-height: 44rpx; margin-bottom: 7rpx; }
.doctor-name { font-size: 30rpx; line-height: 44rpx; }
.doctor-rank { border-radius: 8rpx; padding: 0 10rpx; color: #896a49; background: #f7efdf; font-size: 23rpx; line-height: 40rpx; }
.credential { display: block; font-size: 24rpx; line-height: 34rpx; font-weight: 300; color: #666; }
.booking-action { position: absolute; top: 18rpx; right: 20rpx; border-radius: 32rpx; padding: 0 26rpx; color: #fff; background: linear-gradient(90deg,#70b4ed,#90c4ed); font-size: 27rpx; line-height: 50rpx; }
.specialty { display: flex; align-items: center; justify-content: space-between; gap: 27rpx; padding-right: 8rpx; margin-top: 22rpx; }
.specialty-summary { flex: 1; min-width: 0; overflow: hidden; white-space: nowrap; font-size: 24rpx; line-height: 36rpx; }
.specialty-label { color: #68aada; }
.specialty-arrow { flex: none; width: 0; height: 0; border-inline: 12rpx solid transparent; border-top: 14rpx solid #9bc9e7; }
.appearance-themed { border-radius: var(--appearance-radius); }
.appearance-themed .doctor-name { font-size: 32rpx; }
.appearance-themed .doctor-rank { color: #795a37; background: #f6eedf; }
.appearance-themed .credential { color: #666; font-weight: 400; overflow-wrap: anywhere; }
.appearance-themed .biography {
  display: -webkit-box;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 4;
  overflow: hidden;
  white-space: pre-line;
}
.appearance-themed .booking-action { background: var(--appearance-action); }
.appearance-themed .specialty { min-height: 48rpx; }
.appearance-themed .specialty-label { color: var(--appearance-accent); }
.appearance-themed .specialty-summary { text-overflow: ellipsis; }
.appearance-themed .specialty-arrow { border-top-color: #8faae0; }
.appearance-c .specialty-arrow { border-top-color: #ab985f; }
</style>
