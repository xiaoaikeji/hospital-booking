require "caxlsx"

class ReservationExport
  def self.build(records)
    package = Axlsx::Package.new
    count = 0
    package.workbook.add_worksheet(name: "预约名单", escape_formulas: true) do |sheet|
      sheet.add_row([ *%w[预约号 预约日号 就诊日期 时段 医生 科室], AppointmentSettings.new.patient_label, *%w[年龄 本单联系电话 症状 预约状态] ])
      records.each do |record|
        sheet.add_row([record.order_no, record.daily_number, record.appointment_date.iso8601, record.slot_label,
          record.doctor_name, record.roster_department_name, record.patient_name, record.patient_age, record.patient_mobile,
          record.remark, record.status_label], types: %i[string integer string string string string string integer string string string])
        count += 1
      end
      sheet.column_widths(24, 12, 14, 22, 18, 18, 18, 8, 20, 40, 16)
    end
    [package.to_stream.string, count]
  end
end
