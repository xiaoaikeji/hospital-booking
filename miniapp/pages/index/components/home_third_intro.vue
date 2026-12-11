<script setup>
import { openHomeRegistration } from '../home-actions.js'

defineProps({ banners: { type: Array, required: true } })
const recordsUrl = '/pages/ucenter/appointments'

</script>

<template>
  <view class="third-intro" :class="{ 'with-banner': banners.length }">
    <swiper v-if="banners.length" class="third-swiper" :indicator-dots="banners.length > 1"
      indicator-active-color="#fff" :autoplay="banners.length > 1" :circular="banners.length > 1" :interval="5000">
      <swiper-item v-for="banner in banners" :key="banner.id">
        <custom-page-link :link="banner">
          <image class="third-banner-image" :src="banner.image_url" mode="scaleToFill" :aria-label="banner.name" />
        </custom-page-link>
      </swiper-item>
    </swiper>
    <view class="shortcut-panel">
      <button class="shortcut" aria-label="门诊挂号" @tap="openHomeRegistration">
        <image class="shortcut-icon" src="/static/home/third/registration.png" mode="aspectFit" aria-hidden="true" />
        <view><text class="shortcut-label">门诊挂号</text><text class="shortcut-caption">网络预约挂号</text></view>
      </button>
      <navigator :url="recordsUrl" class="shortcut" aria-label="我的预约">
        <image class="shortcut-icon" src="/static/home/second/consultation.png" mode="aspectFit" aria-hidden="true" />
        <view><text class="shortcut-label">我的预约</text><text class="shortcut-caption">查看预约记录</text></view>
      </navigator>
    </view>
  </view>
</template>

<style scoped>
.third-intro { padding-top: 20rpx; margin-bottom: 25rpx; }
.third-intro.with-banner { padding-top: 0; }
.third-swiper { display: block; width: 100%; height: 405rpx; background: #e7dec3; }
.third-banner-image { display: block; width: 100%; height: 100%; }
.shortcut-panel {
  position: relative;
  z-index: 1;
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  min-height: 150rpx;
  margin: 0 46rpx;
  padding: 12rpx 0 20rpx;
  box-sizing: border-box;
  border-top: 3rpx solid #fff;
  border-radius: 24rpx 24rpx 48% 48% / 24rpx 24rpx 24rpx 24rpx;
  background: linear-gradient(95deg, #e6dcc0, #c6b58b);
}
.with-banner .shortcut-panel { margin-top: -124rpx; }
.shortcut {
  box-sizing: border-box;
  min-width: 0;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 17rpx;
  padding: 0 12rpx;
  margin: 0;
  text-align: left;
  line-height: 1.4;
  background: transparent;
  color: #252529;
}
.shortcut::after { border: 0; }
.shortcut-icon { width: 79rpx; height: 79rpx; flex: none; border-radius: 50%; }
.shortcut-label, .shortcut-caption { display: block; }
.shortcut-label { font-size: 28rpx; }
.shortcut-caption { margin-top: 4rpx; color: #534a37; font-size: 20rpx; }
</style>
