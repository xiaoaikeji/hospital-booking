<script setup>
import { computed, ref } from 'vue'
import { bookingDepartments, bookingDiseases, directoryDemoMode } from '@/store/booking-directory.js'
import { bookingNotice, configurationStatus } from '@/store/app-configuration.js'
import { openBooking } from '@/utils/booking-navigation.js'

const selectedId = ref(null)
const department = computed(() => bookingDepartments.value.find(row => row.id === selectedId.value) || bookingDepartments.value[0])
const diseases = computed(() => bookingDiseases.value.filter(row => row.parent_id === department.value?.id))
const notice = computed(() => bookingNotice.value.trim())
const tickerText = computed(() => '提示：' + notice.value.replace(/\s+/g, ' '))
const tickerDuration = computed(() => Math.max(12, tickerText.value.length / 3) + 's')

function showNotice() {
  uni.showModal({ title: '预约须知', content: notice.value, showCancel: false })
}

function openSchedule(disease) {
  if (directoryDemoMode) return openBooking('schedule', { clinic: disease?.id, demo: true })
  openBooking('schedule', { department_id: department.value.id, disease_id: disease?.id })
}
</script>

<template>
  <view class="department-browser">
    <button v-if="notice" class="booking-ticker" :aria-label="'预约须知，' + notice" @tap="showNotice">
      <view class="ticker-icon" aria-hidden="true"><view class="ticker-speaker" /><view class="ticker-wave" /></view>
      <view class="ticker-window" aria-hidden="true">
        <view class="ticker-track" :style="{ animationDuration: tickerDuration }">
          <text class="ticker-copy">{{ tickerText }}</text>
          <text class="ticker-copy ticker-repeat">{{ tickerText }}</text>
        </view>
      </view>
    </button>
    <view v-if="department" class="department-columns">
      <scroll-view scroll-y class="department-nav" :show-scrollbar="false">
        <button v-for="row in bookingDepartments" :key="row.id" class="department-option"
          :class="{ 'active-department': row.id === department.id }" :aria-pressed="row.id === department.id"
          @tap="selectedId = row.id">{{ row.name }}</button>
      </scroll-view>
      <scroll-view scroll-y class="dept-results" :show-scrollbar="false">
        <view class="disease-options">
          <button v-if="!diseases.length" class="disease-option" @tap="openSchedule()">查看科室排班</button>
          <button v-for="disease in diseases" :key="disease.id" class="disease-option"
            @tap="openSchedule(disease)">{{ disease.name }}</button>
        </view>
      </scroll-view>
    </view>
    <view v-else class="directory-empty" role="status">
      {{ configurationStatus === 'loading' ? '正在读取科室' : configurationStatus === 'error' ? '科室暂不可用' : '暂无科室' }}
    </view>
  </view>
</template>

<style scoped>
.department-browser { position: absolute; inset: 0; display: flex; flex-direction: column; background: #f6f6f7; }
.booking-ticker {
  flex: none;
  display: flex;
  align-items: center;
  gap: 16rpx;
  margin: 20rpx;
  padding: 0 22rpx;
  border-radius: 10rpx;
  background: #eeebe2;
  color: #786438;
  line-height: 60rpx;
  font-size: 25rpx;
  text-align: left;
}
.booking-ticker::after, .department-option::after, .disease-option::after { border: 0; }
.ticker-icon { position: relative; flex: none; width: 27rpx; height: 25rpx; }
.ticker-speaker { position: absolute; top: 4rpx; left: 1rpx; width: 14rpx; height: 16rpx; background: currentColor; clip-path: polygon(0 30%, 35% 30%, 100% 0, 100% 100%, 35% 70%, 0 70%); }
.ticker-wave { position: absolute; top: 6rpx; right: 4rpx; width: 6rpx; height: 13rpx; border-right: 2rpx solid; border-radius: 50%; }
.ticker-window { flex: 1; min-width: 0; overflow: hidden; }
.ticker-track { display: inline-flex; min-width: 200%; width: max-content; animation: scroll-booking-notice 12s linear infinite; }
.ticker-copy { flex: 1 0 auto; padding-right: 56rpx; white-space: nowrap; }
@keyframes scroll-booking-notice { to { transform: translateX(-50%); } }
@media (prefers-reduced-motion: reduce) {
  .ticker-track { display: block; min-width: 0; width: auto; animation: none; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .ticker-copy { padding-right: 0; }
  .ticker-repeat { display: none; }
}
.department-columns { flex: 1; min-height: 0; display: flex; }
.department-nav { flex: none; width: 32%; height: 100%; background: #fff; }
.dept-results { flex: 1; min-width: 0; height: 100%; }
.department-option, .disease-option {
  display: flex;
  align-items: center;
  justify-content: center;
  box-sizing: border-box;
  width: 100%;
  margin: 0;
  padding: 16rpx;
  min-height: 100rpx;
  border-radius: 0;
  background: #fff;
  color: #252529;
  font-size: 29rpx;
  line-height: 1.45;
  overflow-wrap: anywhere;
}
.active-department { position: relative; color: #786438; background: #f6f6f7; }
.active-department::before {
  content: '';
  position: absolute;
  left: 0;
  top: 50%;
  width: 7rpx;
  height: 34rpx;
  border-radius: 0 6rpx 6rpx 0;
  background: #b7a16a;
  transform: translateY(-50%);
}
.disease-options { overflow: hidden; margin: 0 20rpx 20rpx; border-radius: 20rpx; background: #fff; }
.disease-option { color: #555; }
.disease-option + .disease-option { border-top: 1rpx solid #efefef; }
.directory-empty { padding: 58rpx 24rpx; text-align: center; color: #686868; font-size: 26rpx; }
</style>
