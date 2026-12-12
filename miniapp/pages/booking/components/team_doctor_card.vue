<script setup>
import { computed } from 'vue'
import { customAppearance } from '@/store/appearance.js'
import { directoryDemoMode } from '@/store/booking-directory.js'
import { openBooking } from '@/utils/booking-navigation.js'

const props = defineProps({
  doctor: { type: Object, required: true },
  departmentId: { type: String, default: '' },
})

const departments = computed(() => directoryDemoMode ? props.doctor.department : props.doctor.credentials.join('、'))
const action = computed(() => customAppearance.value ? '挂号' : '预约')

function open(target) {
  openBooking(target, { id: props.doctor.id, department_id: props.departmentId, demo: directoryDemoMode })
}
</script>

<template>
  <view class="team-card" :class="{ second: customAppearance }" @tap="open('doctor')">
    <view class="doctor-head">
      <view class="doctor-profile" aria-role="link" :aria-label="doctor.name + '的医生主页'">
        <image class="portrait" :src="doctor.portrait" mode="aspectFill" aria-hidden="true" />
        <view class="doctor-info">
          <view class="identity">
            <text class="name">{{ doctor.name }}</text>
            <text v-if="doctor.title" class="rank">{{ doctor.title }}</text>
          </view>
          <text v-if="departments" class="departments">{{ departments }}</text>
          <text v-if="customAppearance && doctor.biography" class="biography">{{ doctor.biography }}</text>
        </view>
      </view>
      <button class="booking-action" :aria-label="action + doctor.name" @tap.stop="open('form')">{{ action }}</button>
    </view>
    <view v-if="doctor.introduction" class="specialty">
      <view class="specialty-text"><text v-if="!customAppearance" class="specialty-label">擅长</text>{{ doctor.introduction }}</view>
    </view>
  </view>
</template>

<style scoped>
.team-card { padding: 32rpx 0; border-bottom: 1rpx solid #edf0f3; background: #fff; color: #101010; }
.doctor-head, .doctor-profile, .identity { display: flex; align-items: center; gap: 20rpx; }
.doctor-profile, .doctor-info { flex: 1; min-width: 0; }
.portrait { flex: none; display: block; width: 100rpx; height: 100rpx; border-radius: 50%; background: #edf6fc; }
.identity { flex-wrap: wrap; gap: 8rpx 16rpx; overflow-wrap: anywhere; }
.name { font-size: 32rpx; line-height: 44rpx; font-weight: 500; }
.rank { color: #646464; font-size: 25rpx; line-height: 36rpx; }
.departments, .biography { display: block; overflow: hidden; white-space: nowrap; text-overflow: ellipsis; margin-top: 6rpx; color: #646464; font-size: 25rpx; line-height: 36rpx; }
.booking-action {
  flex: none;
  min-width: 118rpx;
  margin: 0;
  padding: 0 22rpx;
  border-radius: 32rpx;
  color: #2877b7;
  background: #edf6fc;
  font-size: 28rpx;
  line-height: 62rpx;
}
.booking-action::after { border: 0; }
.specialty { margin: 10rpx 0 0 120rpx; color: #555; font-size: 26rpx; line-height: 39rpx; }
.specialty-text {
  display: -webkit-box;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 2;
  overflow: hidden;
  overflow-wrap: anywhere;
}
.specialty-label { margin-right: 12rpx; color: #2877b7; }
.second { margin-top: 18rpx; padding: 22rpx 23rpx; border: 0; border-radius: 22rpx; }
.second .doctor-profile { gap: 15rpx; }
.second .name { font-weight: 400; }
.second .rank { padding: 5rpx 10rpx; border-radius: 9rpx; background: #f5eddd; color: #805f37; font-size: 23rpx; line-height: 30rpx; }
.second .booking-action { border: 2rpx solid #6582ca; border-radius: 11rpx; color: var(--appearance-accent); background: #fff; font-size: 30rpx; line-height: 56rpx; }
.second .specialty { margin: 16rpx 0 0; padding: 12rpx 22rpx; border-radius: 12rpx; color: #343434; background: #f4f5f5; font-size: 28rpx; }
</style>
