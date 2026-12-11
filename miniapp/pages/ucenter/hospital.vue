<script setup>
import { appearanceClass } from '@/store/appearance.js'
import { computed, ref, watch } from 'vue'
import { onShow } from '@dcloudio/uni-app'
import { configurationStatus, hospitalProfile } from '@/store/app-configuration.js'
import { checkAppAccess } from '@/utils/app-access.js'
import { callHospital } from '@/utils/call-hospital.js'
import { hospitalLocation, openHospitalLocation } from '@/utils/hospital-location.js'

const hospital = hospitalProfile
const imageRatio = ref(1)
watch(() => hospital.value.image_url, () => { imageRatio.value = 1 })
const showImage = computed(() => hospital.value.image_url && imageRatio.value > 0)
const hasIdentity = computed(() => hospital.value.company_name || showImage.value)
const canNavigate = computed(() => !!hospitalLocation(hospital.value))
const hasContact = computed(() => canNavigate.value || hospital.value.address || hospital.value.mobile || hospital.value.time_range)
function sizeImage({ detail: { width, height } }) {
  imageRatio.value = height > 0 ? width / height : 1
}
onShow(checkAppAccess)
</script>

<template>
  <view class="hospital-page" :class="appearanceClass">
    <view class="hospital-header"><custom-page-header title="医院介绍" back /></view>
    <view v-if="hasIdentity || hasContact" class="hospital-card">
      <view v-if="hasIdentity" class="hospital-identity" :class="{ 'wide-image': showImage && imageRatio >= 1.5 }">
        <view v-if="hospital.company_name" class="hospital-name">{{ hospital.company_name }}</view>
        <image v-if="showImage" :key="hospital.image_url" class="hospital-image" :src="hospital.image_url"
          mode="aspectFit" aria-label="医院图片" :style="imageRatio >= 1.5 ? { aspectRatio: String(imageRatio) } : {}"
          @load="sizeImage" @error="imageRatio = 0" />
      </view>
      <view v-if="hospital.address || canNavigate" class="hospital-location">
        <view v-if="hospital.address" class="address-copy">
          <text class="field-label">医院地址</text>
          <view class="address-value">{{ hospital.address }}</view>
        </view>
        <button v-if="canNavigate" class="route-link" hover-class="link-pressed" @tap="openHospitalLocation()">
          来院路线<view class="chevron" aria-hidden="true" />
        </button>
      </view>
      <button v-if="hospital.mobile" class="hospital-field phone-field" hover-class="link-pressed"
        :aria-label="'拨打医院电话 ' + hospital.mobile" @tap="callHospital(hospital.mobile)">
        <text class="field-label">联系电话</text><text class="field-value">{{ hospital.mobile }}</text>
      </button>
      <view v-if="hospital.time_range" class="hospital-field">
        <text class="field-label">营业时间</text><text class="field-value">{{ hospital.time_range }}</text>
      </view>
    </view>
    <view v-if="hospital.introduction" class="hospital-card">
      <view class="intro-title">医院简介</view>
      <view class="hospital-introduction">{{ hospital.introduction }}</view>
    </view>
    <view v-if="!hasIdentity && !hasContact && !hospital.introduction" class="hospital-card hospital-status" role="status">
      {{ configurationStatus === 'loading' ? '正在读取医院资料' : configurationStatus === 'error' ? '医院资料暂不可用' : '暂无医院资料' }}
    </view>
  </view>
</template>

<style scoped>
.hospital-page { min-height: 100vh; box-sizing: border-box; padding-bottom: max(24rpx, env(safe-area-inset-bottom)); background: #f6f7f9; color: #111; }
.hospital-header { position: sticky; z-index: 1; top: 0; background: #fff; }
.hospital-card { margin: 20rpx 20rpx 0; padding: 0 26rpx; border-radius: 18rpx; background: #fff; font-size: max(30rpx, 16px); line-height: 1.55; }
.hospital-identity { display: flex; align-items: center; justify-content: space-between; gap: 24rpx; padding: 30rpx 0; }
.hospital-name { min-width: 0; font-size: max(38rpx, 20px); font-weight: 600; line-height: 1.35; overflow-wrap: anywhere; }
.hospital-image { flex: none; display: block; width: 112rpx; height: 112rpx; border-radius: 12rpx; }
.wide-image { flex-direction: column; align-items: stretch; }
.wide-image .hospital-image { width: 100%; height: auto; max-height: 320rpx; }
.hospital-location { display: flex; align-items: center; justify-content: space-between; gap: 20rpx; padding: 22rpx 0; }
.hospital-location:not(:first-child), .hospital-field:not(:first-child) { border-top: 1rpx solid #eee; }
.address-copy { min-width: 0; }
.field-label { flex: none; color: #666; font-size: max(28rpx, 15px); }
.address-value { margin-top: 6rpx; overflow-wrap: anywhere; white-space: pre-wrap; }
.route-link, .phone-field { margin: 0; border: 0; color: #2877b7; font-size: max(30rpx, 16px); line-height: 1.5; }
.route-link::after, .phone-field::after { border: 0; }
.route-link { flex: none; display: flex; align-items: center; justify-content: center; gap: 8rpx; min-height: max(88rpx, 48px); padding: 0 12rpx; border-radius: 10rpx; background: #edf6fc; color: #326b94; font-size: max(28rpx, 15px); }
.chevron { width: 10rpx; height: 10rpx; border-top: 2rpx solid currentColor; border-right: 2rpx solid currentColor; transform: rotate(45deg); }
.hospital-field { display: flex; align-items: center; justify-content: space-between; gap: 24rpx; box-sizing: border-box; min-height: max(92rpx, 48px); padding: 18rpx 0; }
.phone-field { width: 100%; border-radius: 0; background: #fff; text-align: left; }
.field-value { min-width: 0; text-align: right; white-space: pre-wrap; overflow-wrap: anywhere; }
.link-pressed { background: #f1f7fa; }
.intro-title { padding-top: 26rpx; font-size: max(32rpx, 17px); font-weight: 600; }
.hospital-introduction { padding: 12rpx 0 28rpx; color: #444; line-height: 1.75; white-space: pre-wrap; overflow-wrap: anywhere; }
.hospital-status { padding: 28rpx 26rpx; color: #666; }
.appearance-themed.hospital-page { background: var(--appearance-surface); }
.appearance-themed .hospital-card { border-radius: var(--appearance-radius); }
.appearance-themed .route-link { color: var(--appearance-accent); background: var(--appearance-tint); }
</style>
