import { ref, watch } from 'vue'
import { onHide, onShow, onUnload } from '@dcloudio/uni-app'
import { bookingStatus, listAppointments, nextChangeAt, statusLabels } from '@/mock/appointments.js'
import { loadAppointmentPage, loadAppointments } from '@/request/appointments.js'
import { demoMode, profile, signedIn } from '@/store/session.js'

export function recordStatus(record, now) {
  return demoMode ? bookingStatus(record, now) : record.status
}

export function recordStatusLabel(record, now) {
  return demoMode ? statusLabels[bookingStatus(record, now)] : record.statusLabel
}

export function useAppointmentRecords(orderNo, statusFilter) {
  const records = ref([])
  const now = ref(Date.now())
  const error = ref('')
  const loading = ref(signedIn.value)
  const hasMore = ref(false)
  const loadingMore = ref(false)
  let page = 1
  let timer
  let revision = 0
  let visible = false

  function updateClock() {
    clearTimeout(timer)
    now.value = Date.now()
    const next = demoMode
      ? records.value.reduce((earliest, record) => Math.min(earliest, nextChangeAt(record, now.value)), Infinity)
      : (orderNo && records.value[0]?.status === 'pending_payment' ? now.value + 1000 : Infinity)
    if (Number.isFinite(next)) timer = setTimeout(updateClock, next - now.value)
  }
  async function getPage(number, before) {
    const status = statusFilter?.value
    if (!demoMode) return loadAppointmentPage(number, before, status)
    const all = listAppointments(profile.value?.user_no).filter(row => {
      if (!status) return true
      const current = bookingStatus(row)
      return status === 'cancelled' ? ['canceled', 'refunded'].includes(current) : current === status
    })
    const start = before ? all.findIndex(row => row.no === before) + 1 : (number - 1) * 20
    return { rows: all.slice(start, start + 20), more: all.length > start + 20 }
  }
  async function more() {
    if (loading.value || loadingMore.value || !hasMore.value) return
    const started = revision
    loadingMore.value = true
    try {
      const result = await getPage(page + 1, records.value[records.value.length - 1].no)
      if (started !== revision) return
      page++
      const seen = new Set(records.value.map(row => row.no))
      records.value.push(...result.rows.filter(row => !seen.has(row.no)))
      hasMore.value = result.more
    } catch {
      if (started === revision) uni.showToast({ title: '读取失败，请重试', icon: 'none' })
    } finally {
      if (started === revision) loadingMore.value = false
    }
  }
  async function refresh() {
    hasMore.value = false
    loadingMore.value = false
    page = 1
    const started = ++revision
    if (!signedIn.value) {
      loading.value = false
      return
    }
    if (!records.value.length) loading.value = true
    try {
      const number = orderNo?.value
      const result = orderNo ? null : await getPage(1)
      const rows = result ? result.rows : demoMode
        ? listAppointments(profile.value?.user_no).filter(row => row.no === number)
        : (number ? await loadAppointments(number) : [])
      if (started !== revision) return
      hasMore.value = result?.more === true
      records.value = rows
      error.value = ''
    } catch (failure) {
      if (started !== revision) return
      records.value = []
      error.value = orderNo && failure.statusCode === 404 ? '' : '读取预约记录失败，点此重试'
    } finally {
      if (started === revision) {
        loading.value = false
        updateClock()
      }
    }
  }
  function replace(record) {
    revision++
    records.value = [record]
    loading.value = false
    error.value = ''
    updateClock()
  }
  function stop() {
    revision++
    clearTimeout(timer)
  }
  watch([signedIn, () => profile.value?.user_no], ([active, owner], [, previousOwner]) => {
    if (active && (!previousOwner || owner === previousOwner)) return
    stop()
    hasMore.value = false
    records.value = []
    error.value = ''
    loading.value = false
    if (visible && active) refresh()
  }, { flush: 'sync' })
  if (statusFilter) watch(statusFilter, () => {
    stop()
    records.value = []
    if (visible) refresh()
  }, { flush: 'sync' })
  onShow(() => { visible = true; refresh() })
  onHide(() => { visible = false; stop() })
  onUnload(stop)
  return { records, now, error, loading, refresh, replace, hasMore, loadingMore, more }
}
