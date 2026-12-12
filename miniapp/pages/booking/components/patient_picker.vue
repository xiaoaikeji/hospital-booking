<script setup>
import { appearanceClass } from '@/store/appearance.js'
import { patientLabel } from '@/store/app-configuration.js'
import { computed, ref } from 'vue'

const props = defineProps({
  patients: { type: Array, required: true },
  selected: String,
  loading: Boolean,
  loadError: Boolean,
})
const emit = defineEmits(['cancel', 'confirm', 'add', 'edit', 'retry'])
const choice = ref(props.selected || '')
const hasChoice = computed(() => props.patients.some(patient => patient.id === choice.value))
</script>

<template>
  <view class="mask" :class="appearanceClass">
    <view class="backdrop" @tap="emit('cancel')" @touchmove.stop.prevent />
    <view class="sheet" aria-role="dialog" :aria-label="`选择${patientLabel}`">
      <view class="sheet-title">选择{{ patientLabel }}</view>
      <view v-if="loadError" class="status">
        <text role="status">暂时无法读取名单</text>
        <button class="picker-button retry" @tap="emit('retry')">重试</button>
      </view>
      <view v-else-if="loading" class="status" role="status">正在读取常用{{ patientLabel }}…</view>
      <view v-else-if="!patients.length" class="status" role="status">暂无常用{{ patientLabel }}</view>
      <scroll-view v-if="patients.length" scroll-y class="list">
        <view v-for="patient in patients" :key="patient.id" class="patient" :class="{ chosen: choice === patient.id }">
          <view class="select-patient" aria-role="radio" :aria-checked="choice === patient.id" @tap="choice = patient.id">
            <view class="radio" aria-hidden="true" />
            <view class="patient-info">
              <view class="patient-name">{{ patient.name }}</view>
              <text class="meta">{{ patient.sex }} · {{ patient.age }}岁</text>
            </view>
          </view>
          <button class="picker-button edit" :aria-label="`编辑${patient.name}`" @tap="emit('edit', patient.id)">编辑</button>
        </view>
      </scroll-view>
      <button class="picker-button add" @tap="emit('add')"><text aria-hidden="true">＋</text> 新增{{ patientLabel }}</button>
      <view class="actions">
        <button class="picker-button action-button cancel" @tap="emit('cancel')">取消</button>
        <button class="picker-button action-button confirm" :class="{ unavailable: !hasChoice }"
          :disabled="!hasChoice" @tap="emit('confirm', choice)">确定</button>
      </view>
    </view>
  </view>
</template>

<style scoped>
.mask {
  --picker-ink: #276595;
  --picker-action: #3176a8;
  --picker-tint: #edf6fc;
  position: fixed;
  z-index: 8;
  inset: 0;
  display: flex;
  align-items: flex-end;
  background: rgba(0,0,0,.4);
}
.mask.appearance-themed {
  --picker-ink: var(--appearance-accent);
  --picker-action: var(--appearance-action);
  --picker-tint: var(--appearance-tint);
}
.backdrop { position: absolute; inset: 0; }
.sheet { position: relative; width: 100%; padding: 32rpx 30rpx calc(24rpx + env(safe-area-inset-bottom)); box-sizing: border-box; border-radius: 28rpx 28rpx 0 0; color: #182531; background: white; animation: slide-up .22s ease-out; }
.sheet-title { margin-bottom: 24rpx; text-align: center; font-size: 34rpx; font-weight: 600; }
.status { padding: 24rpx 16rpx; border-radius: 16rpx; background: #f5f7f9; text-align: center; color: #556271; font-size: 26rpx; }
.list { max-height: 45vh; margin-top: 8rpx; }
.patient { display: flex; align-items: center; gap: 4rpx; padding: 0 8rpx 0 22rpx; border: 2rpx solid #e3e8ed; border-radius: 18rpx; }
.patient + .patient { margin-top: 12rpx; }
.patient.chosen { border-color: var(--picker-action); background: var(--picker-tint); }
.select-patient { display: flex; flex: 1; min-width: 0; align-items: center; gap: 18rpx; padding: 20rpx 0; }
.patient-info { min-width: 0; overflow-wrap: anywhere; }
.patient-name { font-size: 29rpx; font-weight: 600; line-height: 1.4; }
.meta { color: #556271; font-size: 25rpx; line-height: 1.5; }
.radio { display: flex; align-items: center; justify-content: center; box-sizing: border-box; flex-shrink: 0; width: 34rpx; height: 34rpx; border: 2rpx solid #8694a1; border-radius: 50%; }
.chosen .radio { background: var(--picker-action); border-color: var(--picker-action); }
.chosen .radio::after { width: 14rpx; height: 8rpx; margin-top: -3rpx; border: solid #fff; border-width: 0 0 3rpx 3rpx; transform: rotate(-45deg); content: ''; }
.edit, .retry { padding: 0 20rpx; color: var(--picker-ink); background: transparent; font-size: 26rpx; line-height: 80rpx; }
.edit { flex: 0 0 auto; margin: 0; }
.retry { width: fit-content; margin: 0 auto; font-weight: 600; }
.add { margin: 18rpx 0 24rpx; border: 2rpx dashed var(--picker-action); border-radius: 16rpx; color: var(--picker-ink); background: #fff; font-size: 28rpx; line-height: 80rpx; }
.picker-button::after { border: 0; }
.actions { display: flex; gap: 16rpx; padding-top: 20rpx; border-top: 1rpx solid #e8ecf0; }
.action-button { margin: 0; border-radius: 16rpx; font-size: 28rpx; font-weight: 600; line-height: 88rpx; }
.cancel { flex: 1; color: #374655; background: #edf1f4; }
.confirm { flex: 2; background: var(--picker-action); color: white; }
.confirm.unavailable { background: #edf0f3; color: #697582; }
@keyframes slide-up { from { transform: translateY(100%); } to { transform: translateY(0); } }
@media (prefers-reduced-motion: reduce) { .sheet { animation: none; } }
</style>
