import { bookingMode } from '@/pages/booking/booking-mode.js'
import { directoryDemoMode } from '@/store/booking-directory.js'
import { switchFromHomeCard } from '@/utils/guest-tab.js'
import { openBooking } from '@/utils/booking-navigation.js'

export function openHomeRegistration() {
  bookingMode.value = 'department'
  switchFromHomeCard('/pages/booking/index')
}

export function openHomeDisease(disease) {
  openBooking('schedule', directoryDemoMode
    ? { clinic: disease.id }
    : { department_id: disease.parent_id, disease_id: disease.id })
}

export function openHomeReminder(reminder) {
  uni.navigateTo({ url: '/pages/ucenter/appointment_detail?no=' + encodeURIComponent(reminder.order_no) })
}
