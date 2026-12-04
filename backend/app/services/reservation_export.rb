require "caxlsx"

class ReservationExport
  MAX_ROWS = 1000
  LIMIT_MESSAGE = "每次最多导出 #{MAX_ROWS} 笔预约，请缩小筛选范围或勾选本页记录。"
  class TooLarge < StandardError; end

  COLUMNS = %i[id order_no daily_number appointment_date slot_label doctor_name booked_department_id
               booked_parent_name department_name patient_name patient_age patient_mobile remark status].freeze

  def self.build(records)
    records = records.first(MAX_ROWS + 1)
    raise TooLarge, LIMIT_MESSAGE if records.size > MAX_ROWS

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
