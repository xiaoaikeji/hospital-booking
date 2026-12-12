<script setup>
import { computed } from 'vue'
import { appearanceClass, thirdAppearance } from '@/store/appearance.js'
import { bookingDiseases, directoryDemoMode, homepageDoctors as doctors } from '@/store/booking-directory.js'
import { appName, bookingNotice, hospitalProfile, pageLinks, visitReminderEnabled } from '@/store/app-configuration.js'
import { openBooking } from '@/utils/booking-navigation.js'
import { callHospital } from '@/utils/call-hospital.js'
import { openHomeDisease, openHomeRegistration, openHomeReminder } from '../home-actions.js'
import HomeThirdIntro from './home_third_intro.vue'

defineProps({ reminder: Object })

const banners = computed(() => pageLinks.value.home_banner)
const title = computed(() => hospitalProfile.value.company_name?.trim() || appName.value)
const phone = computed(() => hospitalProfile.value.show_phone_on_homepage ? hospitalProfile.value.mobile?.trim() : '')
const notices = computed(() => [
  { title: '医院公告', text: hospitalProfile.value.announcement },
  { title: '预约须知', text: bookingNotice.value },
].filter(({ text }) => typeof text === 'string' && text.trim()))

const { statusBarHeight = 0, windowWidth } = uni.getWindowInfo()
const capsule = uni.getMenuButtonBoundingClientRect()
const hasCapsule = capsule.height > 0 && capsule.top >= statusBarHeight
const headerHeight = hasCapsule ? capsule.height + 2 * (capsule.top - statusBarHeight) : 44
const headerInset = hasCapsule ? windowWidth - capsule.left + 6 : 0

function openDoctor(target, doctor) {
  openBooking(target, { id: doctor.id, demo: directoryDemoMode })
}
</script>

<template>
  <view class="home-page" :class="appearanceClass">
    <view class="home-header" :style="{ paddingTop: statusBarHeight + 'px' }">
      <view class="header-row" :style="{ height: headerHeight + 'px', padding: '0 ' + headerInset + 'px' }">
        <text class="hospital-title">{{ title }}</text>
      </view>
    </view>

    <HomeThirdIntro v-if="thirdAppearance" :banners="banners" />
    <view class="home-content">
      <hospital-consultation v-if="thirdAppearance">
        <view class="consultation-card">
          <view class="consultation-icon" aria-hidden="true"><view class="consultation-bubble" /></view>
          <view class="consultation-copy">
            <text class="consultation-title">在线咨询</text>
            <text class="consultation-caption">一对一在线咨询</text>
          </view>
          <view class="consultation-arrow" aria-hidden="true" />
        </view>
      </hospital-consultation>

      <swiper v-if="!thirdAppearance && banners.length" class="home-banner" :indicator-dots="banners.length > 1"
        indicator-active-color="#fff" :autoplay="banners.length > 1" :circular="banners.length > 1" :interval="5000">
        <swiper-item v-for="banner in banners" :key="banner.id">
          <custom-page-link :link="banner">
            <image class="banner-image" :src="banner.image_url" mode="scaleToFill" :aria-label="banner.name" />
          </custom-page-link>
        </swiper-item>
      </swiper>

      <view v-if="!thirdAppearance" class="entry-grid">
        <view class="entry registration" aria-role="button" aria-label="门诊挂号" @tap="openHomeRegistration">
          <view class="entry-copy">
            <text class="entry-title">门诊挂号</text>
            <text class="entry-description">足不出户轻松挂号</text>
          </view>
          <image class="entry-icon" src="/static/home/second/registration.png" mode="aspectFit" aria-hidden="true" />
        </view>
        <hospital-consultation>
          <view class="entry consultation">
            <view class="entry-copy">
              <text class="entry-title">在线咨询</text>
              <text class="entry-description">一对一在线咨询</text>
            </view>
            <image class="entry-icon" src="/static/home/second/consultation.png" mode="aspectFit" aria-hidden="true" />
          </view>
        </hospital-consultation>
      </view>

      <view v-if="(visitReminderEnabled && (!thirdAppearance || reminder)) || notices.length || phone" class="hospital-info">
        <view v-if="visitReminderEnabled && (!thirdAppearance || reminder)" class="hospital-info-card" :aria-role="reminder ? 'link' : undefined"
          :hover-class="reminder ? 'hospital-info-pressed' : 'none'" @tap="reminder && openHomeReminder(reminder)">
          <text class="hospital-info-title">就诊提醒</text>
          <text class="hospital-info-text">{{ reminder?.text || '暂无预约信息，请先进行预约挂号！' }}</text>
        </view>
        <view v-for="notice in notices" :key="notice.title" class="hospital-info-card">
          <text class="hospital-info-title">{{ notice.title }}</text>
          <text class="hospital-info-text">{{ notice.text }}</text>
        </view>
        <button v-if="phone" class="hospital-info-card hospital-phone" hover-class="hospital-info-pressed"
          :aria-label="'拨打医院电话 ' + phone" @tap="callHospital(phone)">
          <text class="hospital-info-title">联系电话</text>
          <text class="hospital-info-text hospital-phone-number">{{ phone }}</text>
          <view class="hospital-info-chevron" aria-hidden="true" />
        </button>
      </view>

      <view v-if="bookingDiseases.length" class="disease-grid">
        <view v-for="disease in bookingDiseases" :key="disease.id" class="disease"
          aria-role="link" :aria-label="disease.name" @tap="openHomeDisease(disease)">
          <view class="disease-icon">
            <image v-if="disease.image_url" class="disease-art" :src="disease.image_url" mode="aspectFit" aria-hidden="true" />
            <text v-else class="disease-initial" aria-hidden="true">{{ disease.icon || disease.name[0] }}</text>
          </view>
          <text class="disease-label">{{ disease.name }}</text>
        </view>
      </view>

      <view class="doctors-section">
        <view class="doctors-heading">
          <text>医生推荐</text>
          <navigator v-if="!thirdAppearance" class="doctors-more" url="/pages/booking/doctors">全部医生</navigator>
        </view>
        <view v-for="doctor in doctors" :key="doctor.id" class="doctor-card">
          <view class="doctor-head">
            <view class="doctor-profile" aria-role="link" :aria-label="doctor.name" @tap="openDoctor('doctor', doctor)">
              <view class="portrait-wrap">
                <image class="portrait" :src="doctor.portrait" mode="aspectFill" aria-hidden="true" />
              </view>
              <view class="doctor-info">
                <view class="doctor-identity">
                  <text class="doctor-name">{{ doctor.name }}</text>
                  <text v-if="doctor.title" class="doctor-title">{{ doctor.title }}</text>
                </view>
                <text v-if="doctor.biography" class="doctor-summary">{{ doctor.biography }}</text>
              </view>
            </view>
            <button class="book-button" :aria-label="'挂号 ' + doctor.name" @tap="openDoctor('form', doctor)">挂号</button>
          </view>
          <text v-if="doctor.introduction" class="doctor-specialty" @tap="openDoctor('doctor', doctor)">{{ doctor.introduction }}</text>
        </view>
      </view>
    </view>
  </view>
</template>

<style scoped>
.home-page { min-height: 100vh; color: #111; background: #f4f4f4; }
.home-header { position: sticky; z-index: 2; top: 0; background: #fff; }
.header-row { display: flex; align-items: center; justify-content: center; }
.hospital-title {
  overflow: hidden;
  color: #080808;
  font-size: 29rpx;
  font-weight: 600;
  white-space: nowrap;
  text-overflow: ellipsis;
}
.home-content { padding: 22rpx 22rpx 40rpx; }
.home-banner, .entry, .hospital-info-card, .disease-grid, .doctor-card {
  overflow: hidden;
  border-radius: 22rpx;
  background: #fff;
}
.home-banner { width: 100%; height: 320rpx; margin-bottom: 22rpx; }
.banner-image { display: block; width: 100%; height: 100%; }
.entry-grid { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 20rpx; margin-bottom: 22rpx; }
.entry {
  box-sizing: border-box;
  min-height: 159rpx;
  padding: 20rpx 23rpx;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10rpx;
}
.registration { background: linear-gradient(180deg, #dce7f8, #c8dcf2); }
.consultation { background: linear-gradient(180deg, #fdfbe5, #f6f1c9); }
.entry-copy { min-width: 0; }
.entry-title { display: block; color: #1c2d5e; font-size: 38rpx; line-height: 1.25; }
.entry-description { display: block; margin-top: 8rpx; color: #5b6f89; font-size: 23rpx; line-height: 1.3; }
.consultation .entry-description { color: #856638; }
.entry-icon { flex: none; width: 79rpx; height: 79rpx; border-radius: 50%; }
.hospital-info { display: grid; gap: 12rpx; margin-bottom: 22rpx; }
.hospital-info-card {
  box-sizing: border-box;
  min-height: 85rpx;
  padding: 12rpx 23rpx;
  display: flex;
  align-items: center;
  gap: 24rpx;
}
.hospital-info-title {
  flex: none;
  color: #557bc7;
  font-size: 37rpx;
  font-weight: 900;
  line-height: 1.25;
  transform: skewX(-10deg);
}
.hospital-info-text {
  flex: 1;
  min-width: 0;
  color: #6d6d6d;
  font-size: 24rpx;
  line-height: 1.4;
  white-space: pre-wrap;
  overflow-wrap: anywhere;
}
.hospital-phone { width: 100%; margin: 0; text-align: left; }
.hospital-phone::after { border: 0; }
.hospital-phone-number { color: #486db6; }
.hospital-info-pressed { background: #eef4fc; }
.hospital-info-chevron {
  flex: none;
  width: 11rpx;
  height: 11rpx;
  margin-right: 5rpx;
  border-top: 2rpx solid #557bc7;
  border-right: 2rpx solid #557bc7;
  transform: rotate(45deg);
}
.disease-grid { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); row-gap: 24rpx; padding: 26rpx 0 38rpx; }
.disease { min-width: 0; display: flex; flex-direction: column; align-items: center; gap: 8rpx; text-align: center; }
.disease-icon {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 89rpx;
  height: 89rpx;
  border-radius: 22rpx;
  background: linear-gradient(180deg, #96bff5, #77b4f0);
}
.disease-art { width: 66rpx; height: 66rpx; }
.disease-initial { color: #fff; font-size: 38rpx; line-height: 89rpx; }
.disease-label { max-width: 100%; overflow-wrap: anywhere; font-size: 28rpx; line-height: 36rpx; }
.doctors-heading { display: flex; align-items: center; justify-content: space-between; padding: 28rpx 10rpx 23rpx 24rpx; font-size: 28rpx; }
.doctors-more { padding: 8rpx 0 8rpx 12rpx; color: #747474; font-size: 21rpx; }
.doctor-card { padding: 22rpx 23rpx; margin-bottom: 18rpx; }
.doctor-card:last-child { margin-bottom: 0; }
.doctor-head, .doctor-profile, .doctor-identity { display: flex; align-items: center; }
.doctor-head { gap: 24rpx; }
.doctor-profile { flex: 1; min-width: 0; gap: 15rpx; }
.portrait-wrap { flex: none; }
.portrait { display: block; width: 100rpx; height: 100rpx; border-radius: 50%; }
.doctor-info { flex: 1; min-width: 0; }
.doctor-identity { gap: 15rpx; }
.doctor-name { flex: none; font-size: 32rpx; line-height: 1.25; }
.doctor-title {
  min-width: 0;
  padding: 5rpx 10rpx;
  border-radius: 9rpx;
  background: #f5eddd;
  color: #805f37;
  font-size: 23rpx;
  line-height: 1.3;
}
.doctor-summary, .doctor-specialty, .doctor-title { overflow: hidden; white-space: nowrap; text-overflow: ellipsis; }
.doctor-summary { display: block; margin-top: 10rpx; color: #646464; font-size: 28rpx; line-height: 34rpx; }
.doctor-specialty { display: block; margin-top: 11rpx; padding: 12rpx 22rpx; border-radius: 12rpx; background: #f4f5f5; color: #343434; font-size: 28rpx; line-height: 39rpx; }
.book-button {
  flex: none;
  min-width: 118rpx;
  margin: 0;
  padding: 0 18rpx;
  border: 2rpx solid #6582ca;
  border-radius: 11rpx;
  background: #fff;
  color: #557bc7;
  font-size: 30rpx;
  line-height: 55rpx;
}
.book-button::after { border: 0; }
.appearance-c.home-page { background: #f4f4f7; }
.appearance-c .home-content { padding-top: 0; }
.appearance-c .disease-grid { background: transparent; padding-block: 0 16rpx; }
.appearance-c .disease-icon { width: 74rpx; height: 74rpx; border-radius: 15rpx; background: #ccb98f; }
.appearance-c .disease-art { width: 62rpx; height: 62rpx; }
.appearance-c .disease-initial { color: #4f4025; line-height: 74rpx; }
.appearance-c .disease-label { font-size: 25rpx; }
.appearance-c .hospital-info-title, .appearance-c .hospital-phone-number, .appearance-c .book-button { color: var(--appearance-accent); }
.appearance-c .hospital-info-title { transform: none; font-size: 28rpx; font-weight: 600; }
.appearance-c .hospital-info-chevron, .appearance-c .book-button { border-color: var(--appearance-action); }
.appearance-c .hospital-info-pressed { background: #f5efdf; }
.consultation-card {
  display: flex;
  align-items: center;
  gap: 18rpx;
  box-sizing: border-box;
  min-height: 110rpx;
  margin-bottom: 22rpx;
  padding: 16rpx 24rpx;
  border: 1rpx solid #e6d9bc;
  border-radius: var(--appearance-radius);
  background: linear-gradient(100deg, #fffdf8, #f5edda);
}
.consultation-icon {
  display: flex;
  flex: none;
  justify-content: center;
  align-items: center;
  width: 66rpx;
  height: 66rpx;
  border-radius: 18rpx;
  background: var(--appearance-tint);
  color: var(--appearance-accent);
}
.consultation-bubble {
  position: relative;
  width: 32rpx;
  height: 23rpx;
  margin-top: -4rpx;
  border: 3rpx solid currentColor;
  border-radius: 8rpx;
}
.consultation-bubble::before {
  position: absolute;
  bottom: -6rpx;
  left: 5rpx;
  width: 7rpx;
  height: 7rpx;
  border: solid currentColor;
  border-width: 0 0 3rpx 3rpx;
  background: var(--appearance-tint);
  transform: skewY(-34deg);
  content: '';
}
.consultation-bubble::after {
  position: absolute;
  top: 9rpx;
  left: 6rpx;
  width: 4rpx;
  height: 4rpx;
  border-radius: 50%;
  background: currentColor;
  box-shadow: 8rpx 0 currentColor, 16rpx 0 currentColor;
  content: '';
}
.consultation-copy { flex: 1; min-width: 0; }
.consultation-title, .consultation-caption { display: block; line-height: 1.45; }
.consultation-title { color: #43351f; font-size: 29rpx; font-weight: 600; }
.consultation-caption { margin-top: 3rpx; color: #6a5b44; font-size: 23rpx; }
.consultation-arrow {
  flex: none;
  width: 12rpx;
  height: 12rpx;
  border: solid var(--appearance-accent);
  border-width: 3rpx 3rpx 0 0;
  transform: rotate(45deg);
}
</style>
