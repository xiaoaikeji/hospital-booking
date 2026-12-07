<script setup>
import { computed } from 'vue'
import { bookingDiseases, directoryDemoMode, homepageDoctors as doctors } from '@/store/booking-directory.js'
import { bookingMode } from '@/pages/booking/booking-mode.js'
import { switchFromHomeCard } from '@/utils/guest-tab.js'
import { openBooking } from '@/utils/booking-navigation.js'
import { appName, bookingNotice, hospitalProfile, pageLinks } from '@/store/app-configuration.js'
import { callHospital } from '@/utils/call-hospital.js'
import { entries } from '../home-first-mock.js'

defineProps({ reminder: Object })
function openReminder(reminder) {
  uni.navigateTo({ url: '/pages/ucenter/appointment_detail?no=' + encodeURIComponent(reminder.order_no) })
}
const banners = computed(() => pageLinks.value.home_banner)
const homeTitle = computed(() => hospitalProfile.value.company_name?.trim() || appName.value)
const homePhone = computed(() => hospitalProfile.value.show_phone_on_homepage ? hospitalProfile.value.mobile?.trim() : '')
const homeNotices = computed(() => [
  { title: '医院公告', text: hospitalProfile.value.announcement },
  { title: '预约须知', text: bookingNotice.value },
].filter(({ text }) => typeof text === 'string' && text.trim()))

const { statusBarHeight, windowWidth } = uni.getWindowInfo()
const capsule = uni.getMenuButtonBoundingClientRect()
const hasCapsule = capsule.height > 0 && capsule.top >= statusBarHeight
const navigationHeight = hasCapsule ? capsule.height + 2 * (capsule.top - statusBarHeight) : 44
const titleSpace = hasCapsule ? capsule.left - 4 : windowWidth - 88

function openDisease(disease) {
  openBooking('schedule', directoryDemoMode
    ? { clinic: disease.id }
    : { department_id: disease.parent_id, disease_id: disease.id })
}

function openEntry(entry) {
  if (entry.id === 'registration') {
    bookingMode.value = 'department'
    switchFromHomeCard(entry.url)
    return
  }
  uni.navigateTo({ url: entry.url })
}
</script>

<template>
  <view class="home-page">
    <view class="home-navigation" :style="{ paddingTop: statusBarHeight + 'px' }">
      <view class="navigation-row" :style="{ height: navigationHeight + 'px', width: titleSpace + 'px' }">
        <text class="navigation-title">{{ homeTitle }}</text>
      </view>
    </view>
    <view class="home-content">
      <view v-if="banners.length" class="home-banner">
        <swiper class="banner-swiper" :indicator-dots="banners.length > 1" indicator-active-color="#fff"
          :autoplay="banners.length > 1" :circular="banners.length > 1" :interval="5000">
          <swiper-item v-for="banner in banners" :key="banner.id">
            <custom-page-link :link="banner">
              <image class="banner-art" :src="banner.image_url" mode="scaleToFill" :aria-label="banner.name" />
            </custom-page-link>
          </swiper-item>
        </swiper>
        <view v-if="banners.length === 1" class="banner-dot" />
      </view>

      <view v-if="reminder" class="visit-reminder" aria-role="link" hover-class="reminder-pressed" @tap="openReminder(reminder)">
        <view class="reminder-heading">
          <text class="reminder-title">就诊提醒</text>
          <view class="reminder-link">查看预约<view class="chevron" aria-hidden="true" /></view>
        </view>
        <view class="reminder-text">{{ reminder.text }}</view>
      </view>
      <view v-if="homeNotices.length" class="home-notices">
        <view v-for="notice in homeNotices" :key="notice.title" class="home-notice">
          <text class="notice-title">{{ notice.title }}</text>
          <view class="notice-text">{{ notice.text }}</view>
        </view>
      </view>

      <view class="home-entries">
        <view v-for="entry in entries" :key="entry.id" class="entry-card" :class="'entry-' + entry.id"
          role="link" :aria-label="entry.title" @tap="openEntry(entry)">
          <text class="entry-title">{{ entry.title }}</text>
          <text class="entry-description">{{ entry.description }}</text>
          <image class="entry-icon" :src="'/static/home/' + entry.id + '.svg'" mode="aspectFit" />
        </view>
      </view>

      <view class="home-services">
        <hospital-consultation>
          <view class="service-row" hover-class="service-pressed">
            <text>在线咨询</text><view class="chevron" aria-hidden="true" />
          </view>
        </hospital-consultation>
        <button v-if="homePhone" class="service-row home-phone" hover-class="service-pressed"
          :aria-label="'拨打医院电话 ' + homePhone" @tap="callHospital(homePhone)">
          <text class="service-label">联系电话</text><text class="phone-number">{{ homePhone }}</text>
        </button>
      </view>

      <view v-if="bookingDiseases.length" class="clinics-section">
        <text class="section-title">专病门诊</text>
        <view class="clinic-grid">
          <view v-for="disease in bookingDiseases" :key="disease.id" class="clinic-item"
            aria-role="link" :aria-label="disease.name" @tap="openDisease(disease)">
            <image v-if="disease.image_url" class="clinic-icon" :src="disease.image_url" mode="aspectFit" />
            <text v-else class="clinic-icon clinic-initial">{{ disease.icon || Array.from(disease.name)[0] }}</text>
            <text class="clinic-name">{{ disease.name }}</text>
          </view>
        </view>
      </view>

      <view class="doctors-section">
        <view class="doctors-heading">
          <text class="section-title">医生推荐</text>
          <navigator class="doctors-more" url="/pages/booking/doctors" hover-class="none" aria-label="更多医生">更多</navigator>
        </view>
        <view class="doctor-list">
          <view v-for="doctor in doctors" :key="doctor.id" class="doctor-row"
            aria-role="link" :aria-label="doctor.name" @tap="openBooking('doctor', { id: doctor.id, demo: directoryDemoMode })">
            <image class="doctor-portrait" :src="doctor.portrait" mode="aspectFill" :aria-label="doctor.name" />
            <view class="doctor-info">
              <view class="doctor-heading">
                <text class="doctor-name">{{ doctor.name }}</text>
                <text class="doctor-title">{{ doctor.title }}</text>
              </view>
              <text class="doctor-description">{{ doctor.introduction }}</text>
            </view>
          </view>
        </view>
      </view>
    </view>

  </view>
</template>

<style lang="scss" scoped>
.home-page {
  color: #111;
  background: #fff;
}
.home-navigation { position: sticky; z-index: 1; top: 0; background: #f8f8f8; border-bottom: 1rpx solid #f8f8f8; }
.navigation-row { display: flex; align-items: center; }
.navigation-row::before, .navigation-row::after { content: ''; flex: 1 1 0%; }
/* 给左侧留出与微信胶囊等宽的空间，长标题可向左延伸。 */
.navigation-row::before { flex-basis: calc(100vw - 100%); }
.navigation-title {
  flex: none;
  max-width: calc(100% - 12rpx);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  font-size: 30rpx;
  font-weight: 600;
  line-height: 1.4;
}
.home-content { padding: 22rpx 22rpx 0; }
.home-banner {
  position: relative;
  height: 224rpx;
  overflow: hidden;
  border-radius: 17rpx;
  background: #61bfbd;
}
.banner-swiper, .banner-art { display: block; width: 100%; height: 100%; }
.banner-dot {
  pointer-events: none;
  position: absolute;
  left: 50%;
  bottom: 17rpx;
  width: 14rpx;
  height: 14rpx;
  transform: translateX(-50%);
  border-radius: 50%;
  background: #fff;
}
.home-entries {
  display: grid;
  grid-template-columns: 356fr 328fr;
  grid-template-rows: repeat(2, 129rpx);
  gap: 18rpx 22rpx;
}
.home-banner + .home-entries { margin-top: 30rpx; }
.home-banner + .visit-reminder, .home-banner + .home-notices { margin-top: 22rpx; }
.visit-reminder { margin-bottom: 24rpx; padding: 24rpx; border-radius: 17rpx; background: #edf6fc; }
.reminder-pressed { background: #dceef9; }
.reminder-heading, .reminder-link { display: flex; align-items: center; }
.reminder-heading { justify-content: space-between; gap: 16rpx; }
.reminder-title { color: #234c65; font-size: max(34rpx, 18px); font-weight: 600; line-height: 1.4; }
.reminder-link { flex: none; gap: 8rpx; color: #326b94; font-size: max(28rpx, 15px); }
.chevron { flex: none; width: 12rpx; height: 12rpx; margin-right: 3rpx; border-top: 2rpx solid currentColor; border-right: 2rpx solid currentColor; transform: rotate(45deg); }
.reminder-text, .notice-text { white-space: pre-wrap; overflow-wrap: anywhere; }
.reminder-text { margin-top: 12rpx; color: #263f4e; font-size: max(30rpx, 16px); line-height: 1.6; }
.home-notices { margin: 0 22rpx 28rpx; }
.home-notice + .home-notice { margin-top: 18rpx; padding-top: 18rpx; border-top: 1rpx solid #eee; }
.notice-title { color: #333; font-size: max(29rpx, 16px); font-weight: 600; line-height: 1.45; }
.notice-text { margin-top: 4rpx; color: #555; font-size: max(28rpx, 15px); line-height: 1.55; }
.home-services { margin-top: 22rpx; overflow: hidden; border: 1rpx solid #e4e9ed; border-radius: 17rpx; }
.service-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 20rpx;
  box-sizing: border-box;
  width: 100%;
  min-height: max(92rpx, 48px);
  margin: 0;
  padding: 16rpx 22rpx;
  border-radius: 0;
  background: #fff;
  color: #111;
  font-size: max(30rpx, 16px);
  line-height: 1.45;
  text-align: left;
}
.service-row .chevron { color: #326b94; }
.home-phone { border-top: 1rpx solid #eee; }
.home-phone::after { border: 0; }
.service-label { flex: none; }
.phone-number { min-width: 0; color: #2877b7; text-align: right; overflow-wrap: anywhere; }
.service-pressed { background: #f4f7fa; }
.entry-card {
  position: relative;
  overflow: hidden;
  padding: 22rpx 0 0 30rpx;
  box-sizing: border-box;
  border-radius: 17rpx;
}
.entry-title, .entry-description { display: block; }
.entry-title { color: #101010; font-size: 28rpx; line-height: 40rpx; }
.entry-description { margin-top: 18rpx; color: #a1a8aa; font-size: 22rpx; line-height: 31rpx; }
.entry-icon { position: absolute; right: 15rpx; bottom: 22rpx; width: 76rpx; height: 66rpx; }
.entry-registration {
  grid-row: span 2;
  padding-top: 28rpx;
  background: #edf6fc;
  .entry-description { font-size: 24rpx; margin-top: 18rpx; }
  .entry-icon { width: 103rpx; height: 103rpx; right: 24rpx; bottom: 30rpx; }
}
.entry-appointment {
  background: #eefbfd;
  .entry-icon { width: 69rpx; height: 66rpx; right: 21rpx; bottom: 22rpx; }
}
.entry-experts { background: #fdfaf3; }
.clinics-section { margin-top: 32rpx; }
.section-title { display: block; padding-left: 22rpx; font-size: 28rpx; line-height: 42rpx; }
.clinic-grid { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); margin-top: 19rpx; }
.clinic-item { display: flex; flex-direction: column; align-items: center; justify-content: flex-start; min-height: 143rpx; }
.clinic-icon { width: 61rpx; height: 61rpx; margin-top: 9rpx; }
.clinic-initial { color: #62a7db; text-align: center; line-height: 61rpx; font-size: 38rpx; }
.clinic-name { max-width: 100%; overflow-wrap: anywhere; text-align: center; margin-top: 14rpx; font-size: 24rpx; line-height: 38rpx; }
.doctors-section { margin-top: 14rpx; }
.doctors-heading { display: flex; align-items: center; justify-content: space-between; }
.doctors-more { color: #999; font-size: 21rpx; line-height: 36rpx; padding-right: 8rpx; }
.doctor-list { margin-top: 42rpx; }
.doctor-row { display: flex; align-items: flex-start; gap: 16rpx; min-height: 156rpx; }
.doctor-portrait { flex: none; display: block; width: 100rpx; height: 100rpx; border-radius: 50%; }
.doctor-info { flex: 1; min-width: 0; }
.doctor-heading { display: flex; align-items: baseline; gap: 20rpx; line-height: 46rpx; }
.doctor-name { color: #101010; font-size: 30rpx; }
.doctor-title { color: #666; font-size: 25rpx; }
.doctor-description {
  display: -webkit-box;
  overflow: hidden;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 2;
  margin-top: 5rpx;
  color: #777;
  font-size: 24rpx;
  font-weight: 300;
  line-height: 33rpx;
}
</style>
