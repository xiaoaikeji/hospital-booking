<script setup>
import { appearanceClass } from '@/store/appearance.js'
</script>

<template>
  <view class="service-paused" :class="appearanceClass" role="status">
    <text>当前小程序已暂停服务</text>
  </view>
</template>

<style scoped>
.service-paused { padding: 160rpx 32rpx 0; color: #536777; font-size: 32rpx; text-align: center; }
.appearance-themed.service-paused { box-sizing: border-box; min-height: 100vh; background: var(--appearance-surface); }
</style>
