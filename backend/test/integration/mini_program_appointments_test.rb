require "test_helper"

class MiniProgramAppointmentsTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include Rails.application.routes.url_helpers

  setup do
    @day = Date.new(2026, 12, 1)
    travel_to @day.in_time_zone.change(hour: 8, min: 50)
    @mini_program = App.create!(provider: "wechat", status: "active", appid: "fixture_free_booking")
    @owner = User.create!(platform: "wechat", nickname: "测试小王")
    @other = User.create!(platform: "wechat")
    @owner_headers = headers_for(@owner, @mini_program)
    @other_headers = headers_for(@other, @mini_program)
    @department = Department.create!(name: "演示全科")
    @other_department = Department.create!(name: "演示复诊")
    @doctor = Doctor.create!(name: "演示医生", departments: [ @department, @other_department ])
    @schedule = @doctor.schedules.create!(weekday: @day.wday, start_date: @day, time_slot: "AM", capacity: 5)
    @settings = Setting.create!(key: "appointment", settings: { "booking_by_time_slot" => true })
    @path = api_mini_program_appointments_path(@mini_program.appid)
    @selection = { doctor_id: @doctor.id, date: @day.iso8601, time_slot: "AM", mode: "slot", start_time: "09:00", end_time: "09:30" }
  end

  test "a warm public calendar reflects bookings, cancellation and capacity changes immediately" do
    previous_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    assert_equal 5, published_shift.fetch("remaining")
    assert_equal 5, published_shift.fetch("remaining")
    submit
    assert_response :created
    assert_equal 4, published_shift.fetch("remaining")
    Appointment.find_by!(user: @owner).update!(status: "cancelled")
    assert_equal 5, published_shift.fetch("remaining")
    @schedule.update!(capacity: 3)
    assert_equal 3, published_shift.fetch("remaining")
  ensure
    Rails.cache = previous_cache
  end

  test "disease booking validates its parent and keeps its name after the branch is hidden" do
    diseases = [ @department, @other_department ].map { |root| Department.create!(name: "鼻炎", parent: root) }
    unassigned = Department.create!(name: "未关联科室")
    unassigned_disease = Department.create!(name: "鼻炎", parent: unassigned)
    submit(department_id: unassigned.id, disease_id: unassigned_disease.id)
    assert_response :unprocessable_content
    assert_equal "department_unavailable", response.parsed_body.fetch("code")
    submit(disease_id: diseases.last.id)
    assert_response :unprocessable_content
    assert_equal "department_unavailable", response.parsed_body.fetch("code")
    submit(disease_id: diseases.first.id)
    assert_response :created
    number = response.parsed_body.fetch("order_no")
    @department.update!(status: 0)
    diseases.first.update!(name: "新病种名")
    get api_mini_program_appointment_path(@mini_program.appid, number), headers: @owner_headers
    assert_equal "演示全科 → 鼻炎", response.parsed_body.fetch("department_name")
    submit(disease_id: diseases.first.id)
    assert_response :unprocessable_content
  end

  test "reservation dates accept typed ranges and keep invalid filters available for correction" do
    submit
    number = response.parsed_body.fetch("order_no")
    sign_in Admin.create!(username: "roster_dates", role: "operator")
    filters = { q: number, status: "waiting", date_range: "2026-12-01 至 2026-12-02", created_date_range: @day.iso8601 }

    get admins_reservations_path, params: filters
    assert_response :success
    assert_select "tbody tr", text: /#{number}/
    post export_admins_reservations_path, params: filters
    assert_response :success
    assert_equal ScheduleExport::CONTENT_TYPE, response.media_type

    invalid = filters.merge(date_range: "2026-02-30", created_date_range: "2026-12-03 – 2026-12-01")
    get admins_reservations_path, params: invalid
    assert_response :unprocessable_content
    assert_select "input[name=q][value=?]", number
    assert_select "input[name=status][value=waiting]"
    invalid.slice(:date_range, :created_date_range).each do |field, value|
      assert_select "input.is-invalid[name=?][value=?][aria-describedby=?]", field.to_s, value, "reservation-#{field}-error"
      assert_select "#reservation-#{field}-error.d-block"
    end
    assert_select "table tbody tr", count: 0
    assert_select "button[data-bs-target='#reservation-export'][disabled]"
    assert_no_difference -> { Log.where(action: "appointment.export", status: "success").count } do
      post export_admins_reservations_path, params: invalid
      assert_redirected_to admins_reservations_path(invalid)
    end
  end

  test "the front desk filters by the booked root after a disease changes department" do
    disease = Department.create!(name: "鼻炎", parent: @department)
    submit(disease_id: disease.id)
    assert_response :created
    current = Appointment.sole
    legacy = current.dup
    legacy.update!(department: disease, department_name: disease.name, order_no: Appointment.generate_order_no,
      daily_number: 2, idempotency_key: SecureRandom.uuid)
    disease.update!(parent: @other_department)
    submit(department_id: @other_department.id, disease_id: disease.id, patient_name: "虚构乙")
    assert_response :created
    third = Appointment.find_by!(order_no: response.parsed_body.fetch("order_no"))

    sign_in Admin.create!(username: "history_operator", role: "operator")
    { @department => [ legacy, current ], @other_department => [ third ] }.each do |root, expected|
      get admins_reservations_path, params: { department_id: root.id }
      assert_equal expected.map(&:order_no).sort, css_select("tbody tr td:nth-child(2) a").map(&:text).map(&:strip).sort
      assert_select "tbody tr", text: /#{root.name} → 鼻炎/, count: expected.size
    end
    path = css_select('nav[aria-label="科室"] a').find { |a| a.text == "#{@department.name} → 鼻炎" }
    @doctor.update!(status: 0, name: "改名医生")
    get path["href"]
    assert_select "tbody tr", count: 2
    doctor_link = css_select('nav[aria-label="医生"] a').find { |a| a.text.include?(current.doctor_name) }
    get doctor_link["href"]
    assert_select "tbody tr", count: 2
    get admins_reservations_path, params: { q: current.doctor_name }
    assert_select "tbody tr", count: 0
    assert_equal "鼻炎", legacy.reload.department_name
    legacy.update_columns(booked_department_id: nil, booked_parent_name: nil)
    get admins_reservations_path, params: { department_id: "unverified" }
    assert_select "tbody tr", count: 1, text: /原科室待核实 · 鼻炎/
    assert_select "td a", text: legacy.order_no
  end

  test "reservation and statistics filters offer directory choices before any booking and after empty results" do
    Department.create!(name: "演示病种", parent: @department)
    unbooked = Doctor.create!(name: "未预约医生", departments: [ @other_department ])
    removed = Doctor.create!(name: "已移除医生", deleted_at: Time.current)
    sign_in Admin.create!(username: "filter_front_desk", role: "customer_service")
    assert_equal 0, Appointment.count

    get admins_reservations_path
    assert_equal %w[预约状态 退款状态 预约时段], css_select("section[aria-label='预约筛选条件'] > .list-group nav").map { |nav| nav["aria-label"] }
    assert_equal %w[科室 医生 来源小程序 记录范围], css_select("#reservation-extra nav").map { |nav| nav["aria-label"] }
    assert_select "#reservation-extra.collapse:not(.show)"

    get admins_reservations_path, params: { department_id: @other_department.id, doctor_id: unbooked.id }
    assert_select "#reservation-extra.show"
    assert_select 'nav[aria-label="科室"] a', text: @department.name
    assert_select 'nav[aria-label="科室"] a[aria-current=page]', text: @other_department.name
    assert_select 'nav[aria-label="科室"] a', text: "演示病种", count: 0
    assert_select 'nav[aria-label="医生"] a', text: @doctor.name
    assert_select 'nav[aria-label="医生"] a', text: removed.name, count: 0
    assert_select 'nav[aria-label="医生"] a[aria-current=page]', text: unbooked.name
    assert_select ".empty-title", text: "暂无预约"

    get admins_reservation_statistics_path, params: { doctor_id: unbooked.id, channel: "missing" }
    assert_select 'nav[aria-label="医生"] a[aria-current=page]', text: unbooked.name
    assert_select 'nav[aria-label="医生"] a', text: @doctor.name
    assert_select "th", text: /实付/, count: 0

    submit
    assert_response :created
    number = response.parsed_body.fetch("order_no")
    get admins_reservations_path, params: { doctor_id: unbooked.id, status: "confirmed", date_range: @day.iso8601, q: number }
    assert_select ".empty-title", text: "暂无预约"
    booked_link = css_select('nav[aria-label="医生"] a').find { |link| link.text == @doctor.name }
    get booked_link["href"]
    assert_select 'nav[aria-label="医生"] a[aria-current=page]', text: @doctor.name
    assert_select "tbody tr", text: /#{number}/

    get admins_reservation_statistics_path, params: { doctor_id: unbooked.id, period: "day" }
    assert_select 'nav[aria-label="医生"] a[aria-current=page]', text: unbooked.name
    assert_select 'nav[aria-label="医生"] a', text: @doctor.name
  end

  test "owning account and admin read the original snapshots after profile and directory edits and the visit end" do
    @owner.verify_mobile!("10000000001")
    hospital = Setting.create!(key: "hospital", settings: { "company_name" => "虚构门诊部", "address" => "示例路 1 号" })
    patient = @owner.patients.create!(name: "测试妈妈", gender: 2, age: 64)
    assert_difference -> { Appointment.count }, 1 do
      submit(patient_id: patient.id, patient_name: "客户端无效姓名", patient_age: 1, remark: "虚构症状")
      assert_response :created
    end
    number = response.parsed_body.fetch("order_no")
    assert_match(/\A261201[0-9]{6}\z/, number)
    record = Appointment.find_by!(order_no: number)
    assert_equal [ @owner.id, patient.id, @doctor.id, @department.id ], record.attributes.values_at("user_id", "patient_id", "doctor_id", "department_id")
    assert_equal [ "confirmed", "paid", 0, 0, "none", nil ], record.attributes.values_at("status", "payment_status", "fee_cents", "paid_amount_cents", "payment_channel", "transaction_no")
    assert_equal [ "测试妈妈", 64, "10000000002", "虚构症状" ], record.attributes.values_at("patient_name", "patient_age", "patient_mobile", "remark")
    assert_equal "10000000001", @owner.reload.verified_mobile
    audit = Log.find_by!(action: "appointment.create", target_id: record.id)
    assert_equal [ "user", @owner.id, "Appointment", "success", { "order_no" => number } ],
      [ audit.source, audit.actor_id, audit.target_type, audit.status, audit.details ]
    assert_nil audit.ip_address

    patient.update!(name: "测试妈妈新名字", age: 65)
    @doctor.update!(name: "演示医生新名", fee: 2)
    @department.update!(name: "演示全科新名")
    hospital.update!(settings: { "address" => "示例路 2 号" })
    travel 2.hours
    detail = api_mini_program_appointment_path(@mini_program.appid, number)
    get detail, headers: @owner_headers
    assert_response :ok
    assert_equal [ "测试妈妈", 64, "演示医生", "演示全科", "待就诊", "09:00–09:30" ],
      response.parsed_body.values_at("patient_name", "patient_age", "doctor_name", "department_name", "status_label", "slot_label")
    assert_equal "示例路 1 号", response.parsed_body.dig("hospital_snapshot", "address")
    get @path, headers: @owner_headers
    assert_response :ok
    row = response.parsed_body.fetch("appointments").sole
    assert_equal number, row.fetch("order_no")
    assert_not row.key?("patient_mobile")
    get detail, headers: @other_headers
    assert_response :not_found
    get @path, headers: @other_headers
    assert_empty response.parsed_body.fetch("appointments")
    sharing_app = App.create!(provider: "wechat", status: "active", appid: "fixture_shared_booking")
    get api_mini_program_appointment_path(sharing_app.appid, number), headers: headers_for(@owner, sharing_app)
    assert_response :ok

    get admins_reservation_path(number)
    assert_redirected_to new_admin_session_path
    Admin::ROLES.each_key do |role|
      sign_in Admin.create!(username: "reservation_#{role}", role: role)
      get admins_reservations_path, params: { q: number }
      assert_response :ok
      assert_select "td a", text: number
      get admins_reservation_path(number)
      assert_response :ok
      [ "测试妈妈", "64 岁", "演示医生", "演示全科", "10000000002" ].each { |value| assert_select "dd", text: value }
      assert_select ".badge", text: "待就诊"
      assert_select "a, button", text: /编辑预约|取消预约|删除预约|开始服务/, count: 0
    end
    get admins_reservation_previews_path
    assert_response :ok
    assert_includes response.body, "预约演示"
    refute_includes response.body, number
  end

  test "moving the clinic clears its old pin and preserves each booking's original destination" do
    sign_in Admin.create!(username: "hospital_move", role: "super_admin")
    save_profile = lambda do |values|
      patch admins_system_settings_hospital_path, params: { hospital: values.merge(revision: HospitalProfile.new.revision) }
      assert_redirected_to edit_admins_system_settings_hospital_path
    end
    public_hospital = lambda do
      get api_app_configuration_path(@mini_program.provider, @mini_program.appid)
      assert_response :success
      response.parsed_body.fetch("hospital")
    end
    book = lambda do |start_time, end_time|
      submit(start_time: start_time, end_time: end_time)
      assert_response :created
      response.parsed_body.fetch("order_no")
    end
    east = { "address_longitude" => 120.1, "address_latitude" => 30.1 }
    west = { "address_longitude" => 120.2, "address_latitude" => 30.2 }
    old_address = { "address" => "示例东院" }
    new_address = { "address" => "示例西院" }
    snapshot_fields = [ "address", *east.keys ]

    save_profile.call(old_address.merge(east))
    first = book.call("09:00", "09:30")
    save_profile.call(address: " 示例东院 ", announcement: "正常接诊")
    assert_equal old_address.merge(east), public_hospital.call.slice(*snapshot_fields)

    get edit_admins_system_settings_hospital_path
    old_revision = css_select("#hospital_revision").sole["value"]
    save_profile.call(new_address)
    assert_equal new_address, public_hospital.call.slice(*snapshot_fields)
    assert_equal snapshot_fields.sort, Log.where(action: "hospital.update").order(:id).last.details.fetch("fields").sort
    second = book.call("09:30", "10:00")
    save_profile.call(mobile: "10000000009")
    assert_equal new_address, public_hospital.call.slice(*snapshot_fields)

    save_profile.call(west)
    assert_equal new_address.merge(west), public_hospital.call.slice(*snapshot_fields)
    patch admins_system_settings_hospital_path, params: { hospital: old_address.merge(revision: old_revision, announcement: "新公告") }
    assert_response :conflict
    assert_select ".alert-danger", text: /医院资料已变化/
    assert_select "#hospital_address[value=?]", new_address.fetch("address")
    revision = css_select("#hospital_revision").sole["value"]
    assert_equal new_address.merge(west), public_hospital.call.slice(*snapshot_fields)
    patch admins_system_settings_hospital_path, params: { hospital: new_address.merge(revision: revision, announcement: "新公告") }
    assert_response :redirect
    assert_equal new_address.merge(west, "announcement" => "新公告"), public_hospital.call.slice(*snapshot_fields, "announcement")

    third = book.call("10:00", "10:30")
    [ [first, old_address.merge(east)], [second, new_address], [third, new_address.merge(west)] ].each do |number, destination|
      get api_mini_program_appointment_path(@mini_program.appid, number), headers: @owner_headers
      assert_response :success
      assert_equal destination, response.parsed_body.fetch("hospital_snapshot").slice(*snapshot_fields)
    end

    save_profile.call(old_address.merge(east))
    assert_equal old_address.merge(east), public_hospital.call.slice(*snapshot_fields)
  end

  test "reservation time filtering uses the saved booking window and current hospital shifts before pagination" do
    submit
    assert_response :created
    base = Appointment.sole
    base.update!(time_slot: "FULL")
    sample = lambda do |shift, clock, label|
      starts = Time.zone.parse("#{@day} #{clock}") if clock
      copy = base.dup
      copy.daily_number = Appointment.where(appointment_date: @day).maximum(:daily_number) + 1
      copy.update!(time_slot: shift, slot_label: label, booking_start_at: starts, booking_end_at: starts && starts + 30.minutes,
        idempotency_key: SecureRandom.uuid, order_no: Appointment.generate_order_no)
      copy.order_no
    end
    morning = sample.call("AM", nil, "上午 09:00–09:30")
    first = sample.call("AM", "08:00", "08:00–08:30")
    last = sample.call("FULL", "11:30", "11:30–12:00")
    noon = sample.call("FULL", "12:00", "12:00–12:30")
    evening = sample.call("NIGHT", "17:00", "17:00–17:30")
    full = sample.call("FULL", nil, "全天 08:00–17:00")
    sign_in Admin.create!(username: "filter_operator", role: "operator")
    results = lambda do |value|
      get admins_reservations_path, params: { booking_time: value, department_id: @department.id }
      assert_response :ok
      css_select("tbody tr td:nth-child(2) a").map { |link| link.text.strip }.sort
    end
    assert_equal [ morning, first, base.order_no, last ].sort, results.call("AM")
    assert_equal [ noon ], results.call("PM")
    assert_equal [ evening ], results.call("NIGHT")
    assert_equal [ full ], results.call("FULL")
    assert_equal [ base.order_no ], results.call("09:00–09:30")

    @settings.update!(settings: { "booking_morning_end_at" => "11:30" })
    assert_equal [ morning, first, base.order_no ].sort, results.call("AM")
    assert_equal [ last ], results.call("11:30–12:00")
    assert_select "tbody td", text: /11:30–12:00/
    @settings.update!(settings: { "booking_morning_begin_at" => "09:00", "booking_morning_end_at" => "09:30" })
    assert_equal [ morning, base.order_no ].sort, results.call("AM")
    assert_equal [ base.order_no ], results.call("09:00–09:30")

    20.times { sample.call("AM", nil, "上午 09:00–09:30") }
    options = %w[08:00–08:30 09:00–09:30 11:30–12:00 12:00–12:30 17:00–17:30]
    [ 1, 2 ].each do |page|
      get admins_reservations_path, params: { page: page }
      assert_select "nav[aria-label='预约时段'] > a", count: 5
      assert_select "nav[aria-label='预约时段'] > a[title='09:00–09:30']", text: "上午"
      assert_equal options, css_select("nav[aria-label='预约时段'] .dropdown-item").map(&:text)
    end
    get admins_reservations_path, params: { department_id: @other_department.id }
    assert_empty css_select("nav[aria-label='预约时段'] a").map(&:text).grep(/–/)
  end

  test "a selected half hour stays visible when another department has only a later booking" do
    submit
    assert_response :created
    submit(department_id: @other_department.id, start_time: "09:30", end_time: "10:00")
    assert_response :created
    other_number = response.parsed_body.fetch("order_no")
    sign_in Admin.create!(username: "filter_operator", role: "operator")

    slot = "09:00–09:30"
    get admins_reservations_path, params: { department_id: @other_department.id, booking_time: slot }
    assert_select "nav[aria-label='预约时段'] button.active", text: slot
    assert_select "nav[aria-label='预约时段'] .dropdown-item.active", text: slot
    assert_select "nav[aria-label='预约时段'] > a.active", count: 0
    assert_select "tbody tr", count: 0
    get admins_reservations_path, params: { department_id: @other_department.id, booking_time: "" }
    assert_select "tbody tr", count: 1
    assert_select "td a", text: other_number
  end

  test "replay precedes fee, cutoff and availability and never saves a second frequent patient" do
    @schedule.update!(capacity: 1)
    payload = { idempotency_key: "fixture-retry-after-response-loss", save_patient: true }
    assert_difference [ -> { Appointment.count }, -> { @owner.patients.count } ], 1 do
      submit(**payload)
      assert_response :created
    end
    number = response.parsed_body.fetch("order_no")
    assert_equal 0, published_shift.fetch("remaining")
    @doctor.update!(fee: 9)
    travel 10.minutes
    assert_no_difference [ -> { Appointment.count }, -> { @owner.patients.count }, -> { Log.where(action: "appointment.create").count } ] do
      submit(**payload)
      assert_response :ok
      assert_equal [ number, "replayed" ], response.parsed_body.values_at("order_no", "outcome")
    end
  end

  test "a saved patient gets the existing booking for the same half hour, across departments and an all-day override" do
    patient = @owner.patients.create!(name: "测试妈妈", gender: 2, age: 64)
    submit(patient_id: patient.id)
    assert_response :created
    first = response.parsed_body.fetch("order_no")
    change_shift("FULL")
    submit(patient_id: patient.id, time_slot: "FULL", department_id: @other_department.id)
    assert_response :ok
    assert_equal [ first, "already_booked" ], response.parsed_body.values_at("order_no", "outcome")

    submit(patient_id: patient.id, time_slot: "FULL", start_time: "09:30", end_time: "10:00")
    assert_response :created
    another = @owner.patients.create!(name: "测试妈妈", gender: 2, age: 65)
    submit(patient_id: another.id, time_slot: "FULL")
    assert_response :created

    assert_no_difference -> { Appointment.count } do
      submit(time_slot: "FULL", patient_name: patient.name, save_patient: true)
      assert_rejected "same_name"
    end
    submit(time_slot: "FULL", patient_name: patient.name, confirm_same_name: true)
    assert_response :created
    assert_equal 1, published_shift.fetch("remaining")
  end

  test "whole-shift duplicate uses the original shift even if the configured times change" do
    @settings.update!(settings: {})
    patient = @owner.patients.create!(name: "测试就诊人", gender: 2, age: 40)
    submit(patient_id: patient.id, mode: "shift", start_time: "08:00", end_time: "12:00")
    assert_response :created
    first = response.parsed_body.fetch("order_no")
    @settings.update!(settings: { "booking_morning_end_at" => "11:30" })
    submit(patient_id: patient.id, mode: "shift", start_time: "08:00", end_time: "11:30")
    assert_response :ok
    assert_equal [ first, "already_booked" ], response.parsed_body.values_at("order_no", "outcome")
  end

  test "write rejects at exact half-hour start and exact whole shift end after confirmation saw a seat" do
    assert checked.fetch("bookable")
    travel 10.minutes
    assert_no_difference [ -> { Appointment.count }, -> { @owner.patients.count } ] do
      submit(save_patient: true)
      assert_rejected "slot_closed"
    end
    @settings.update!(settings: {})
    whole = { mode: "shift", start_time: "08:00", end_time: "12:00" }
    travel_to @day.in_time_zone.change(hour: 11, min: 59, sec: 59)
    assert checked(**whole).fetch("bookable")
    travel 1.second
    assert_no_difference -> { Appointment.count } do
      submit(**whole)
      assert_rejected "slot_closed"
    end
  end

  test "four actual morning bookings leave one all-day seat and preserve their original windows" do
    4.times do |index|
      submit(patient_name: "虚构就诊人#{index}")
      assert_response :created
    end
    assert_equal [ "AM", 1 ], published_shift.values_at("time_slot", "remaining")
    operator = Admin.create!(username: "fixture_schedule_operator", role: "operator")
    sign_in operator
    editor = ScheduleEditor.new(doctor: @doctor, actor: operator, request: nil)
    patch date_adjustment_admins_doctor_schedule_path(@doctor), params: {
      date: @day.iso8601, revision: editor.date_revision(@day), date_adjustment: { time_slot: "PM", capacity: "5" }
    }
    assert_response :see_other
    follow_redirect!
    assert_includes response.body, "上午已有 4 笔预约，请联系受影响的患者"
    assert_equal [ "PM", 5 ], published_shift.values_at("time_slot", "remaining")
    change_shift("FULL")
    full = published_shift
    assert_equal [ "FULL", 5, 1 ], full.values_at("time_slot", "total", "remaining")
    assert_equal 1, full.fetch("slots").find { |slot| slot["start_time"] == "09:00" }.fetch("remaining")
    submit(time_slot: "FULL", start_time: "14:00", end_time: "14:30")
    assert_response :created
    assert_equal 0, published_shift.fetch("remaining")
    assert_equal [ [ "AM", "09:00–09:30" ] ] * 4, @owner.appointments.where(time_slot: "AM").pluck(:time_slot, :slot_label)
  end

  test "a booked half-hour stays full when hospital hours move it to another shift" do
    @settings.update!(settings: @settings.settings.merge(Schedule::NIGHT_SETTING => true))
    @schedule.update!(time_slot: "PM")
    @doctor.schedules.create!(weekday: @day.wday, start_date: @day, time_slot: "NIGHT", capacity: 10)
    afternoon = { time_slot: "PM", start_time: "16:30", end_time: "17:00" }
    5.times do |index|
      submit(patient_name: "满号示例#{index}", **afternoon)
      assert_response :created
    end
    @settings.update!(settings: @settings.settings.merge(
      "booking_afternoon_end_at" => "16:30", "booking_evening_begin_at" => "16:30"
    ))
    night = published_shift("NIGHT")
    assert_equal 5, night.fetch("remaining")
    assert_equal [ "16:30", "17:00", 0 ], night.fetch("slots").first.values_at("start_time", "end_time", "remaining")
    assert_equal 5, published_shift("PM").fetch("remaining")

    evening = afternoon.merge(time_slot: "NIGHT")
    assert_not checked(**evening).fetch("bookable")
    submit(patient_name: "满号示例重选", **evening)
    assert_rejected "slot_full"
    assert_equal [ [ "PM", "16:30–17:00" ] ] * 5, @owner.appointments.pluck(:time_slot, :slot_label)
  end

  test "component actions and container examples open their demo reservation" do
    sign_in Admin.create!(username: "fixture_component_operator", role: "operator")
    get admins_components_path(tab: "actions")
    assert_response :ok
    assert_select "a[href=?]", admins_reservation_preview_path(1)
    assert_select "a[href=?]", edit_admins_reservation_preview_path(1)
    get admins_components_path(tab: "containers")
    assert_response :ok
    assert_select "a[href=?]", admins_reservation_preview_path(1), text: "完整详情"
    get admins_reservation_preview_path(1)
    assert_response :ok
  end

  test "invalid department, symptoms and phone requirements never consume a seat or save a patient" do
    outside = Department.create!(name: "未关联科室")
    foreign_patient = @other.patients.create!(name: "他人档案", gender: 1, age: 40)
    @settings.update!(settings: @settings.settings.merge("require_booking_remark" => true, "require_mobile_auth" => true))
    assert_no_difference [ -> { Appointment.count }, -> { @owner.patients.count } ] do
      submit(patient_id: foreign_patient.id)
      assert_rejected "patient_not_found"
      submit(department_id: outside.id, save_patient: true)
      assert_rejected "department_unavailable"
      submit(remark: " \u3000 ", save_patient: true)
      assert_rejected "symptoms_required"
      submit(remark: "症" * 501, save_patient: true)
      assert_rejected "symptoms_too_long"
      submit(remark: "虚构症状", save_patient: true)
      assert_rejected "phone_required"
    end
    assert_equal 5, published_shift.fetch("remaining")
    assert Log.where(action: "appointment.create", status: "failed").all? { |log| log.details.keys == [ "reason" ] }
    @owner.verify_mobile!("10000000001")
    @doctor.update!(fee: 9.5)
    assert_no_difference [ -> { Appointment.count }, -> { @owner.patients.count } ] do
      submit(remark: "虚构症状", save_patient: true)
      assert_response :service_unavailable
      assert_equal "payment_unavailable", response.parsed_body.fetch("code")
    end
    @doctor.update!(fee: 0)
    submit(remark: "症" * 500, save_patient: true)
    assert_response :created
    assert_equal 500, Appointment.sole.remark.length
  end

  test "roster export includes every match and removed bookings remain admin readable" do
    submit(patient_name: "样单妈妈", remark: "示例症状")
    order = Appointment.sole
    20.times do |i|
      copy = order.dup
      copy.update!(order_no: Appointment.generate_order_no, daily_number: i + 2, idempotency_key: SecureRandom.uuid)
    end
    sign_in Admin.create!(username: "fixture_roster_operator", role: "operator")
    filters = { q: "样单妈妈", department_id: @department.id, doctor_id: @doctor.id, source_appid: @mini_program.appid,
      date_type: "created", date_range: @day.iso8601, booking_time: "09:00–09:30", page: 2 }
    get admins_reservations_path, params: filters
    assert_response :success
    assert_select "tbody tr", count: 1
    stub_const(ReservationExport, :MAX_ROWS, 20) do
      get admins_reservations_path, params: filters
      assert_select "button[name=export_scope][value=all][disabled]"
      post export_admins_reservations_path, params: filters
      assert_response :see_other
      assert_nil response.headers["Content-Disposition"]
      assert_equal ReservationExport::LIMIT_MESSAGE, flash[:alert]
      assert_equal ReservationExport::LIMIT_MESSAGE, Log.where(action: "appointment.export").last!.details["reason"]
      post export_admins_reservations_path, params: filters.merge(export_scope: "selected", selected_ids: [order.id])
      assert_response :success
    end
    order.update_column(:created_at, @day.yesterday.in_time_zone.noon)
    both = filters.except(:date_type, :page).merge(created_date_range: @day.yesterday.iso8601)
    get admins_reservations_path, params: both
    assert_select "tbody tr", count: 1, text: /#{order.order_no}/
    get admins_reservations_path, params: both.merge(date_range: @day.tomorrow.iso8601)
    assert_select "tbody tr", count: 0
    post export_admins_reservations_path, params: both
    Zip::File.open_buffer(StringIO.new(response.body)) do |zip|
      rows = Nokogiri::XML(zip.read("xl/worksheets/sheet1.xml")).remove_namespaces!.xpath("//sheetData/row").drop(1)
      assert_equal [order.order_no], rows.map { |row| row.xpath("c").first.text }
    end
    order.update_column(:created_at, @day.in_time_zone.noon)
    post export_admins_reservations_path, params: filters
    assert_response :success
    Zip::File.open_buffer(StringIO.new(response.body)) do |zip|
      sheet = Nokogiri::XML(zip.read("xl/worksheets/sheet1.xml")).remove_namespaces!
      rows = sheet.xpath("//sheetData/row").drop(1)
      assert_equal 21, rows.size
      expected = [order.order_no, "1", @day.iso8601, order.slot_label, order.doctor_name, order.department_name,
        "样单妈妈", "38", "10000000002", "示例症状", "待就诊"]
      assert_includes rows.map { |row| row.xpath("c").map(&:text) }, expected
    end
    audit = Log.where(action: "appointment.export").order(:id).last!
    assert_equal 21, audit.details["export_count"]
    assert_equal "按当前筛选导出全部", OperationLogDetails.for(audit).rows["导出范围"]
    refute_includes audit.details.to_s, order.patient_name

    post export_admins_reservations_path, params: filters.merge(export_scope: "selected", selected_ids: [order.id])
    assert_response :success
    Zip::File.open_buffer(StringIO.new(response.body)) do |zip|
      rows = Nokogiri::XML(zip.read("xl/worksheets/sheet1.xml")).remove_namespaces!.xpath("//sheetData/row").drop(1)
      assert_equal [order.order_no], rows.map { |row| row.xpath("c").first.text }
    end

    outside_filter = Appointment.where.not(id: order.id).first!
    outside_filter.update!(patient_name: "另一位患者")
    post export_admins_reservations_path, params: filters.merge(export_scope: "selected", selected_ids: [order.id, outside_filter.id])
    assert_response :see_other
    assert_nil response.headers["Content-Disposition"]
    failed_export = Log.where(action: "appointment.export").last!
    assert_equal "failed", failed_export.status
    get admins_operation_log_path(failed_export)
    assert_select "dd", text: "仅导出已选"
    assert_select "dd", text: Admins::ExportSelection::INVALID

    post export_admins_reservations_path, params: filters.merge(export_scope: "selected")
    assert_response :see_other
    assert_nil response.headers["Content-Disposition"]

    patch complete_admins_reservation_path(order.order_no)
    delete admins_reservation_path(order.order_no), params: { settlement_note: "虚构办结备注" }
    assert_equal "[FILTERED]", request.filtered_parameters["settlement_note"]
    assert_predicate order.reload, :deleted_at?
    get api_mini_program_appointment_path(@mini_program.appid, order.order_no), headers: @owner_headers
    assert_response :not_found
    sign_in Admin.create!(username: "fixture_roster_support", role: "customer_service")
    get admins_reservations_path, params: { visibility: "removed" }
    assert_select "td a", text: order.order_no
    get admins_reservation_path(order.order_no)
    assert_response :success
    post export_admins_reservations_path, params: { export_scope: "selected", selected_ids: [order.id] }
    assert_response :forbidden
    delete admins_reservation_path(order.order_no)
    assert_response :forbidden
  end

  test "continuing the patient list after a removal still returns the next older appointment" do
    submit
    oldest = Appointment.sole
    20.times do |index|
      oldest.dup.update!(order_no: Appointment.generate_order_no, daily_number: index + 2,
        idempotency_key: SecureRandom.uuid, status: "completed", completed_at: Time.current)
    end
    get @path, headers: @owner_headers
    first_page = response.parsed_body.fetch("appointments")
    assert_equal 20, first_page.size
    boundary = first_page.last.fetch("order_no")
    sign_in Admin.create!(username: "roster_review_operator", role: "operator")
    delete admins_reservation_path(boundary)
    assert_predicate Appointment.find_by!(order_no: boundary), :deleted_at?

    get @path, params: { before: boundary, page: 2 }, headers: @owner_headers
    assert_response :success
    assert_equal [oldest.order_no], response.parsed_body.fetch("appointments").pluck("order_no")
    assert_equal false, response.parsed_body.fetch("has_more")
    get @path, params: { before: boundary }, headers: @other_headers
    assert_response :not_found
  end

  test "patient list applies the appointment status before pagination and stays scoped to the account" do
    submit
    first = Appointment.sole
    completed = first.dup
    completed.update!(order_no: Appointment.generate_order_no, daily_number: 2,
      idempotency_key: SecureRandom.uuid, status: "completed", completed_at: Time.current)

    get @path, params: { status: "confirmed" }, headers: @owner_headers
    assert_response :success
    assert_equal [first.order_no], response.parsed_body.fetch("appointments").pluck("order_no")
    get @path, params: { status: "completed" }, headers: @owner_headers
    assert_equal [completed.order_no], response.parsed_body.fetch("appointments").pluck("order_no")
    get @path, params: { status: "completed", before: completed.order_no }, headers: @owner_headers
    assert_empty response.parsed_body.fetch("appointments")
    get @path, params: { status: "confirmed" }, headers: @other_headers
    assert_empty response.parsed_body.fetch("appointments")
  end

  test "home reminder finds a family booking beyond page one and observes its original end" do
    submit(patient_name: "样单妈妈")
    mom = Appointment.sole
    20.times do |i|
      copy = mom.dup
      copy.update!(daily_number: i + 2, order_no: Appointment.generate_order_no, idempotency_key: SecureRandom.uuid,
        status: "completed", completed_at: Time.current)
    end
    get @path, headers: @owner_headers
    assert_equal [20, true], [response.parsed_body["appointments"].size, response.parsed_body["has_more"]]
    get @path, headers: @owner_headers, params: { page: 2 }
    assert_equal mom.order_no, response.parsed_body["appointments"].sole.fetch("order_no")
    route = reminder_api_mini_program_appointments_path(@mini_program.appid)
    config_path = api_app_configuration_path(@mini_program.provider, @mini_program.appid)
    get config_path
    assert_response :success
    assert_equal true, response.parsed_body.dig("appointment", "visit_reminder_enabled")
    travel_to @day.in_time_zone.change(hour: 9, min: 10)
    @settings.update!(settings: @settings.settings.merge("visit_reminder_text" => "{patient} · {slot}"))
    get route, headers: @owner_headers
    assert_includes response.parsed_body.dig("reminder", "text"), "样单妈妈"
    assert_equal "样单妈妈 · 09:00–09:30", response.parsed_body.dig("reminder", "text")
    get route, headers: @other_headers
    assert_nil response.parsed_body["reminder"]
    travel_to @day.in_time_zone.change(hour: 9, min: 30)
    get route, headers: @owner_headers
    assert_nil response.parsed_body["reminder"]
    mom.update!(booking_start_at: nil, booking_end_at: nil, slot_label: "上午 08:00–12:00", refund_status: "partial")
    get route, headers: @owner_headers
    assert_equal mom.order_no, response.parsed_body.dig("reminder", "order_no")
    assert_equal "样单妈妈 · 上午", response.parsed_body.dig("reminder", "text")
    travel_to @day.in_time_zone.noon
    get route, headers: @owner_headers
    assert_nil response.parsed_body["reminder"]

    travel_to @day.in_time_zone.change(hour: 9, min: 15)
    next_visit = Appointment.where(status: "completed").first
    next_visit.update!(status: "confirmed", completed_at: nil, booking_start_at: @day.in_time_zone.change(hour: 10),
      booking_end_at: @day.in_time_zone.change(hour: 11))
    mom.update!(status: "completed", completed_at: Time.current)
    get route, headers: @owner_headers
    assert_equal next_visit.order_no, response.parsed_body.dig("reminder", "order_no")
    @settings.update!(settings: @settings.settings.merge("visit_reminder_enabled" => false))
    get config_path
    assert_response :success
    assert_equal false, response.parsed_body.dig("appointment", "visit_reminder_enabled")
    get route, headers: @owner_headers
    assert_nil response.parsed_body["reminder"]
  end

  test "statistics separate order date, visit registration, channel and money permissions" do
    submit
    order = Appointment.sole
    monday = Time.zone.local(2026, 11, 30, 23, 55)
    wednesday = monday.to_date + 2
    order.update!(created_at: monday, paid_at: monday + 10.minutes, paid_amount_cents: 2000, fee_cents: 2000,
      completed_at: wednesday.in_time_zone.noon, status: "completed", appointment_date: wednesday, deleted_at: monday + 2.days,
      refund_status: "partial", refunded_amount_cents: 300)
    @owner.user_apps.first.update!(first_entry: { "channel_scene" => "示例渠道" })
    travel_to wednesday.in_time_zone.change(hour: 15)
    sign_in Admin.create!(username: "fixture_stats", role: "operator")
    get admins_reservation_statistics_path, params: { channel: "示例渠道", period: "week", unit: "day" }
    assert_response :success
    rows = css_select("tbody tr").map { |row| row.element_children.map { |cell| cell.text.squish } }
    assert_equal [["2026-12-02", "0", "0", "1", "0"], ["2026-11-30", "1", "1", "0", "20"]], rows
    get admins_reservation_statistics_path, params: { channel: "其他渠道" }
    assert_select "tbody tr", count: 0
    order.update_column(:mch_id, "sample_merchant")
    get admins_reservation_statistics_path, params: { channel: "示例渠道", exclude_merchant: "sample_merchant" }
    assert_select "tbody tr", count: 0
    assert_select 'nav[aria-label="排除商户号"] a.active', text: "sample_merchant"
    sign_in Admin.create!(username: "fixture_stats_read", role: "customer_service")
    get admins_reservation_statistics_path, params: { exclude_merchant: "sample_merchant" }
    assert_response :success
    assert_select 'nav[aria-label="排除商户号"]', count: 0
    assert_not_includes response.body, "sample_merchant"
    assert_select "tbody tr", count: 2
    assert_select "th", text: /实付/, count: 0
  end

  test "zero cash successes, returns and unpaid closures preserve distinct statistics" do
    submit
    original = Appointment.sole
    [
      { status: "cancelled", payment_status: "paid", payment_channel: "wechat_jsapi", fee_cents: 2000, payable_amount_cents: 2000 },
      { status: "cancel_requested", payment_status: "paid" },
      { status: "pending_payment", payment_status: "unpaid" },
      { status: "cancelled", payment_status: "closed" }
    ].each_with_index do |attributes, i|
      copy = original.dup
      copy.update!(**attributes, order_no: Appointment.generate_order_no, idempotency_key: SecureRandom.uuid,
        daily_number: (i + 2 if attributes[:payment_status] == "paid"))
    end
    sign_in Admin.create!(username: "fixture_stats_zero", role: "operator")
    %w[day week month quarter half_year year].zip(%w[hour day week month year day]).each do |period, unit|
      get admins_reservation_statistics_path, params: { period: period, unit: unit, doctor_id: @doctor.id, app: "wechat/#{@mini_program.appid}" }
      assert_response :success
      assert_equal %w[3 2 0 0], css_select("tbody tr").sole.css("td").map(&:text)
    end
  end

  test "clinic dashboard keeps removed visits in trends and protects financial totals" do
    submit
    record = Appointment.sole
    record.update!(created_at: @day.yesterday.noon, appointment_date: @day.yesterday,
      completed_at: Time.current, deleted_at: Time.current, status: "completed",
      paid_at: Time.current, payment_channel: "wechat_jsapi", paid_amount_cents: 1234)
    sign_in Admin.create!(username: "fixture_clinic", role: "operator")
    get admins_root_path, params: { date: @day.yesterday.iso8601 }
    assert_response :success
    assert_equal %w[0 1 0 12.34], css_select("main section:first-child .display-6").map(&:text)
    chart = JSON.parse(css_select("[data-admin-chart]").sole["data-admin-chart"])
    assert_equal 1, chart.fetch("series").sole.fetch("data").first
    assert_select "main tbody tr", count: 0
    sign_in Admin.create!(username: "fixture_clinic_reader", role: "customer_service")
    get admins_root_path, params: { period: "year", finance: "true" }
    assert_response :success
    assert_not_includes response.body, "12.34"
    assert_select "main h2", text: "退号待审核", count: 0
    assert_select "main .display-6", count: 3
  end

  test "the clinic distinguishes a day off from an empty or hidden shift" do
    submit
    sign_in Admin.create!(username: "clinic_calendar", role: "operator")
    @doctor.schedules.create!(weekday: @day.wday, start_date: @day, end_date: @day, time_slot: "OFF")
    get admins_root_path
    assert_select "#schedule", text: /休诊.*原预约仍待接诊 1 笔/m
    get admins_root_path(date: @day.tomorrow)
    assert_select "#schedule", text: /无排班/
    change_shift("NIGHT")
    get admins_root_path
    assert_select "#schedule", text: /无排班/
    @settings.update!(settings: @settings.settings.merge(Schedule::NIGHT_SETTING => true))
    get admins_root_path
    assert_select "#schedule", text: /晚班/
    assert_select "#schedule button[title*='按当前排班规则显示']", count: 0
    travel_to @day.tomorrow.noon
    get admins_root_path(date: @day)
    assert_select "#schedule button[title*='按当前排班规则显示']"
    assert_select "main tbody", text: /虚构就诊人/
  end

  test "the patient review preview and queue share ordering and exclude staff differences" do
    submit
    first = Appointment.sole
    records = 7.times.map do |index|
      record = index.zero? ? first : first.dup
      kind, actor = index == 6 ? %w[admin_refund Admin] : %w[cancel User]
      record.update!(order_no: Appointment.generate_order_no, idempotency_key: SecureRandom.uuid,
        appointment_date: @day + index.days, patient_name: "虚构#{index}", created_at: @day.noon - index.hours,
        cancel_requested_at: @day.noon + [3, 5, 4, 0, 2, 1, 6].fetch(index).hours,
        refund_data: { items: [{ kind: kind, status: "requested", requested_by_type: actor }] })
      record
    end
    sign_in Admin.create!(username: "review_queue", role: "operator")
    get admins_root_path
    card = css_select("section.card").find { |section| section.at_css("h2")&.text == "退号待审核" }
    assert_equal "6 笔", card.at_css(".badge").text
    expected = records.first(6).sort_by(&:cancel_requested_at).map(&:patient_name)
    links = card.css("a.list-group-item")
    assert_equal 5, links.size
    expected.first(5).zip(links).each { |name, link| assert_includes link.text, name }
    get card.at_css(".card-footer a")["href"]
    assert_equal expected, css_select("main tbody tr td:nth-child(3)").map { |cell| cell.text.strip }
    get admins_reservations_path(refund_status: "requested")
    assert_select "main tbody tr", count: 7
  end

  test "removing the roster constraint retains the selected doctor and visit day" do
    submit
    current = Appointment.sole
    removed = current.dup
    removed.update!(order_no: Appointment.generate_order_no, idempotency_key: SecureRandom.uuid,
      daily_number: 2, deleted_at: Time.current)
    sign_in Admin.create!(username: "roster_reader", role: "customer_service")
    Appointment::ROSTER_LABELS.each_key do |status|
      get admins_reservations_path(date_range: @day.iso8601, doctor_id: @doctor.id, status: status)
      assert_select "main a[aria-label=?]", "查看预约 #{current.order_no}"
      get css_select("nav[aria-label='记录范围'] a").last["href"]
      assert_select "main tbody tr", count: 1
      assert_select "main a[aria-label=?]", "查看预约 #{removed.order_no}"
      assert_select "nav[aria-label='预约状态'] a.active", text: "全部"
      assert_select "nav[aria-label='医生'] a.active", text: @doctor.name
      assert_select "input[name=date_range][value=?]", @day.iso8601
    end
  end

  test "reservation search groups invalid dates once without reporting an empty result" do
    sign_in Admin.create!(username: "fixture_search_feedback", role: "operator")
    [ { date_range: "2026-02-29" }, { created_date_range: "abc" },
      { date_range: "2026-12-30 至 2026-12-01", created_date_range: "2026-02-29" } ].each do |filters|
      get admins_reservations_path, params: filters
      assert_response :unprocessable_content
      assert_select ".list-search .list-feedback", count: 1
      assert_select ".list-feedback .feedback-item", count: filters.size
      assert_select ".list-date .invalid-feedback, .empty-title, .pagination, tbody tr", count: 0
      assert_select "input[aria-invalid=true]", count: filters.size
      filters.each do |key, value|
        assert_select "input[aria-invalid=true][name=?][value=?][aria-describedby=?]", key.to_s, value, "reservation-#{key}-error"
        assert_select ".list-feedback a[href=?]", "#reservation-#{key}"
        assert_select ".list-feedback #reservation-#{key}-error", count: 1
      end
      assert_select "button[data-bs-target='#reservation-export'][disabled]"
    end
    get admins_reservations_path, params: { date_range: "2026-12-10" }
    assert_response :ok
    assert_select ".list-feedback, input[aria-invalid=true]", count: 0
    assert_select ".empty-title", text: "暂无预约"
  end

  private

  def headers_for(user, app)
    identity = user.user_apps.create!(app: app, openid: "fixture-#{user.id}")
    { "Authorization" => "Bearer #{MiniProgramSession.issue!(identity).fetch(:token)}" }
  end

  def submit(**changes)
    draft = @selection.merge(
      department_id: @department.id, idempotency_key: SecureRandom.uuid,
      patient_name: "虚构就诊人", patient_age: 38, patient_gender: 2, patient_mobile: "10000000002"
    )
    post @path, params: { appointment: draft.merge(changes) }, headers: @owner_headers, as: :json
  end

  def assert_rejected(code)
    assert_response :unprocessable_content
    assert_equal code, response.parsed_body.fetch("code")
  end

  def checked(**changes)
    get api_mini_program_appointment_check_path(@mini_program.appid), params: @selection.merge(changes), headers: @owner_headers
    assert_response :ok
    response.parsed_body
  end

  def published_shift(time_slot = nil)
    get api_app_configuration_path("wechat", @mini_program.appid), params: { schedule_format: "time_slots" }
    assert_response :ok
    shifts = response.parsed_body.fetch("schedule").first.fetch("availability").fetch(@doctor.id.to_s)
    time_slot ? shifts.find { |shift| shift["time_slot"] == time_slot } : shifts.sole
  end

  def change_shift(shift)
    override = @doctor.schedules.find_or_initialize_by(start_date: @day, end_date: @day)
    override.update!(weekday: @day.wday, time_slot: shift, capacity: 5)
  end
end
