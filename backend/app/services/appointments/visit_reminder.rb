module Appointments
  class VisitReminder
    DEFAULT_TEXT = "{patient}，您预约了{visit_date} {slot}的{department}{doctor}，请按时就诊。"
    FIELDS = {
      "patient" => ["就诊人", "陈妈妈"], "visit_date" => ["就诊日期", "2030-05-06"],
      "slot" => ["时段", "09:00–09:30"], "department" => ["科室", "内科"], "doctor" => ["医生", "王医生"]
    }.transform_values { |label, example| { "label" => label, "example" => example } }.freeze

    def self.for(user, now: Time.current)
      settings = AppointmentSettings.new
      return unless settings.enabled?("visit_reminder_enabled")

      candidates = user.appointments.current.where(status: "confirmed", appointment_date: now.to_date..)
      visits = candidates.filter_map do |order|
        start_at, end_at = order.booking_start_at, order.booking_end_at
        unless end_at
          # Whole-shift bookings preserve the original hours in their label.
          range = order.slot_label.match(/(\d{2}:\d{2})[–-](\d{2}:\d{2})\z/)
          next unless range
          indices = range.captures.map { |clock| AppointmentSettings::SLOT_TIMES.index(clock) }
          next if indices.any?(&:nil?)
          start_at, end_at = indices.map { |index| order.appointment_date.in_time_zone + index * AppointmentSettings::SLOT_MINUTES.minutes }
        end
        [start_at, order.id, end_at, order] if end_at > now
      end
      visit = visits.min_by { |start_at, id, *| [start_at, id] }
      return unless visit

      _, _, end_at, order = visit
      slot = order.booking_start_at ? order.slot_label : ScheduleCalendar::SHIFT_LABELS.fetch(order.time_slot)
      data = { patient: order.patient_name, visit_date: order.appointment_date.iso8601, slot: slot,
        department: order.roster_department_name, doctor: order.doctor_name }
      message = Notifications::Variables.render([{ type: "text", content: { text: settings.reminder_text } }],
        fields: FIELDS, data: data, max_text_bytes: nil).sole
      { order_no: order.order_no, text: message.dig("content", "text"), expires_at: end_at.iso8601 }
    end
  end
end
