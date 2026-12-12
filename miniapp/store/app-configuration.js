import { computed, ref } from 'vue'
import { name as defaultAppName } from '@/manifest.json'
import { demoPageLinks } from '@/mock/page-links.js'
import { loadAppConfiguration } from '@/request/http.js'
import { applyPresentation, clearPresentationForPause } from '@/store/appearance.js'

const appConfiguration = ref(null)
export const configurationStatus = ref('loading')
export const bookingClock = ref(null)
const scheduleCurrent = ref(false)
const disabledListeners = new Set()
let pending
let revision = 0

export function elapsedTime() {
  return typeof performance !== 'undefined' && typeof performance.now === 'function' ? performance.now() : Date.now()
}

export function bookingNow() {
  const sample = bookingClock.value
  return sample ? sample.serverTime + Math.max(0, elapsedTime() - sample.receivedAt) : null
}

export function onAppDisabled(listener) {
  disabledListeners.add(listener)
  return () => disabledListeners.delete(listener)
}

function notifyAppDisabled() {
  for (const listener of disabledListeners) listener()
}

export function markAppDisabled() {
  revision++
  if (configurationStatus.value !== 'disabled') clearPresentationForPause()
  appConfiguration.value = null
  scheduleCurrent.value = false
  bookingClock.value = null
  configurationStatus.value = 'disabled'
  notifyAppDisabled()
}

export function refreshAppConfiguration({ fresh = false } = {}) {
  if (pending && !fresh) return pending
  if (fresh) scheduleCurrent.value = false
  if (configurationStatus.value !== 'disabled') configurationStatus.value = 'loading'

  const started = ++revision
  const serverTimeAtRequest = bookingNow()
  const request = loadAppConfiguration().then(({ status, config }) => {
    if (started !== revision) return
    scheduleCurrent.value = status === 'ready'
    if (status === 'ready') {
      applyPresentation(config)
      appConfiguration.value = config
      if (Number.isFinite(config.server_time) && Number.isFinite(config.schedule_refresh_at)) {
        // A reply sampled during this request may arrive after a cutoff we have already reached.
        const serverTime = serverTimeAtRequest !== null && config.server_time >= serverTimeAtRequest
          ? Math.max(config.server_time, bookingNow())
          : config.server_time
        bookingClock.value = { serverTime, refreshAt: config.schedule_refresh_at, receivedAt: elapsedTime() }
      } else {
        bookingClock.value = null
      }
    }
    if (status === 'demo') applyPresentation(null)
    if (status === 'disabled') {
      if (configurationStatus.value !== 'disabled') clearPresentationForPause()
      appConfiguration.value = null
      bookingClock.value = null
      configurationStatus.value = 'disabled'
      notifyAppDisabled()
      return
    }
    // 停用已由服务端确认，后续读取失败时仍等待明确恢复。
    if (status !== 'error' || configurationStatus.value !== 'disabled') configurationStatus.value = status
  }).finally(() => { if (pending === request) pending = null })
  pending = request
  return request
}

export const appName = computed(() => {
  const nickname = configurationStatus.value === 'error' ? '' : appConfiguration.value?.nickname
  return (typeof nickname === 'string' && nickname.trim()) || defaultAppName
})

const emptyPageLinks = { home_banner: [], profile_menu: [] }
export const pageLinks = computed(() => {
  if (configurationStatus.value === 'demo') return demoPageLinks
  return appConfiguration.value?.links ?? emptyPageLinks
})

export const hospitalProfile = computed(() => appConfiguration.value?.hospital ?? {})
export const consultation = computed(() => appConfiguration.value?.appointment ?? {})
export const patientLabel = computed(() => appConfiguration.value?.appointment?.patient_label || '就诊人')
export const bookingNotice = computed(() => appConfiguration.value?.appointment?.booking_notice ?? '')
export const visitReminderEnabled = computed(() => appConfiguration.value?.appointment?.visit_reminder_enabled ?? true)
export const showUnscheduledDoctors = computed(() => appConfiguration.value?.appointment?.show_unscheduled_doctors ?? true)
export const bookingSymptomsRequired = computed(() => appConfiguration.value?.appointment?.require_booking_remark ?? false)
export const displayFreeFeeWhenFeeIsZero = computed(() => appConfiguration.value?.appointment?.display_free_fee_when_fee_is_zero ?? true)
export const displayHospitalAddress = computed(() => appConfiguration.value?.appointment?.display_hospital_address ?? false)

const emptyDirectory = { departments: [], doctors: [] }
export const bookingDirectory = computed(() => appConfiguration.value?.directory ?? emptyDirectory)
export const bookingSchedule = computed(() => scheduleCurrent.value && bookingClock.value ? (appConfiguration.value?.schedule ?? []) : [])
