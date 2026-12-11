module AdminsHelper
  LOG_ACTIONS = Log::OPERATION_EVENTS.to_h { |(_category, action), label| [ action, label ] }.freeze
  APPOINTMENT_SETTING_TABS = {
    "booking" => "预约规则", "schedule" => "号源班次", "reminder" => "就诊提醒", "consultation" => "在线咨询", "refunds" => "退款规则"
  }.freeze

  def patient_label = @patient_label ||= AppointmentSettings.new.patient_label

  def directory_list_context
    params.permit(:q, :status, :department_id, :display_on_homepage, :sort).to_h.symbolize_keys.merge(list_page_params)
  end

  def financial_navigation_kind
    return request.path_parameters[:kind] if controller_path == "admins/financial_records"

    @list_context&.fetch(:ledger, nil) if controller_path == "admins/reservations"
  end

  def shortcut_navigation
    reservations = controller_path == "admins/reservations" && financial_navigation_kind.nil?
    filters = @list_context || {}
    today = { date_range: Date.current.iso8601, status: "waiting" }
    clinic = reservations && filters.slice(:date_range, :status, :doctor_id) == today
    reviews = reservations && filters[:refund_status] == "patient_cancel"
    [
      [ "首页", admins_root_path, :home, controller_path == "admins/dashboard" ],
      [ "预约列表", admins_reservations_path, :calendar, reservations && !clinic && !reviews ],
      [ "今日接诊", admins_reservations_path(period: "today", status: "waiting"), :clock, clinic && !reviews ],
      ([ "退号待审", admins_reservations_path(refund_status: "patient_cancel"), :history, reviews ] if current_admin.maintain_booking_directory?),
      [ "用户列表", admins_users_path, :users, controller_path == "admins/users" ],
      [ "医生列表", admins_doctors_path, :stethoscope, %w[admins/doctors admins/doctor_schedules].include?(controller_path) ],
      ([ "收款记录", admins_payment_records_path, :wallet, financial_navigation_kind == "payments" ] if current_admin.view_financial_records?)
    ].compact
  end

  def settings_navigation
    {
      "医院设置" => [
        [ "医院资料", edit_admins_system_settings_hospital_path, "admins/system_settings/hospital" ],
        *APPOINTMENT_SETTING_TABS.map do |tab, label|
          [ label, edit_admins_system_settings_appointment_path(tab: tab), "admins/system_settings/appointment", tab ]
        end
      ],
      "接入设置" => [
        [ "微信支付", edit_admins_system_settings_wechat_pay_path, "admins/system_settings/wechat_pay" ],
        [ "地图服务", edit_admins_system_settings_map_path, "admins/system_settings/map" ],
        [ "企业微信", edit_admins_system_settings_wecom_notifications_path, "admins/system_settings/wecom_notifications" ],
        [ "存储设置", edit_admins_system_settings_storage_path, "admins/system_settings/storage" ]
      ],
      "外观设置" => [[ "外观设置", edit_admins_system_settings_appearance_path, "admins/system_settings/appearance" ]]
    }
  end

  def management_navigation_groups
    booking_pages = [
      [ "预约列表", admins_reservations_path, ("admins/reservations" unless financial_navigation_kind) ],
      [ "预约统计", admins_reservation_statistics_path, "admins/reservation_statistics" ],
      [ "用户列表", admins_users_path, "admins/users" ]
    ]
    if current_admin.view_financial_records?
      booking_pages << [ "收款记录", admins_payment_records_path, (controller_path if financial_navigation_kind == "payments") ]
      booking_pages << [ "退款记录", admins_refund_records_path, (controller_path if financial_navigation_kind == "refunds") ]
    end
    hospital_pages = [
      [ "医生列表", admins_doctors_path, %w[admins/doctors admins/doctor_schedules] ],
      [ "科室列表", admins_departments_path, "admins/departments" ]
    ]
    groups = [
      [ "预约管理", :calendar, booking_pages ],
      [ "医院管理", :building_hospital, hospital_pages ]
    ]
    system_pages = []
    if current_admin.super_admin?
      groups << [ "应用管理", :device_mobile, [
        [ "应用列表", admins_apps_path, %w[admins/apps admins/plugins admins/app_plugins admins/wechat_qrcodes admins/template_messages] ],
        [ "用户共享", edit_admins_user_sharing_path, "admins/user_sharing" ],
        [ "公众号菜单", admins_official_account_menus_path, "admins/official_account_menus" ],
        [ "公众号回复", admins_reply_contents_path, %w[admins/reply_contents admins/reply_rules] ]
      ] ]
      groups << [ "运营管理", :templates, [
        [ "小程序页面", admins_page_links_path, "admins/page_links" ],
        [ "小程序外观", admins_mini_program_appearance_path, "admins/mini_program_appearances" ],
        [ "渠道二维码", admins_channel_qrcodes_path, "admins/channel_qrcodes" ],
        [ "通用海报", admins_posters_path, %w[admins/posters admins/poster_codes] ],
        [ "通知列表", admins_hospital_notices_path, "admins/hospital_notices" ],
        [ "通知记录", admins_notifications_path, %w[admins/notifications admins/wechat_notifications] ]
      ] ]
      settings_navigation.each do |label, tabs|
        pages = label == "医院设置" ? hospital_pages : system_pages
        controllers = tabs.map { |_, _, controller| controller }.uniq
        pages << [ label, tabs.first.second, controllers ]
      end
      system_pages << [ "管理员列表", admins_administrators_path, "admins/administrators" ]
    end
    system_pages << [ "操作日志", admins_operation_logs_path, "admins/operation_logs" ]
    if current_admin.super_admin?
      system_pages << [ "系统记录", admins_system_logs_path, "admins/system_logs" ]
      system_pages << [ "后台任务", admins_background_jobs_path, "admins/background_jobs" ]
    end
    groups << [ "系统管理", :settings, system_pages ]
  end

  def mini_program_scope_options(apps, shared: false)
    options = shared ? { nil => "通用配置" } : {}
    names = (options.values + apps.map(&:display_name)).tally
    apps.each do |app|
      name = app.display_name
      options[app.id] = names.fetch(name) > 1 ? "#{name} · #{app.appid}" : name
    end
    options
  end

  def admin_appearance
    @admin_appearance ||= AppearanceSettings.new(admin: current_admin)
  end

  def admin_theme_attributes
    admin_appearance.values.filter_map do |key, value|
      [ "data-bs-#{key.dasherize}", value ] unless value == AppearanceSettings::TABLER_DEFAULTS.fetch(key)
    end.to_h
  end

  def admin_field_class(record, field, base = "form-control")
    class_names(base, "is-invalid" => record.errors[field].any?)
  end

  def admin_thumbnail_image_class(variant, size, fit)
    case variant
    when :banner then "home-banner-preview img-fluid d-block rounded"
    when :tile then class_names("w-100 h-100 rounded border", ("bg-body-tertiary" if fit == "object-contain"), fit)
    else class_names("avatar rounded", size, fit)
    end
  end

  def admin_field_errors(record, field)
    return if record.errors[field].empty?
    admin_field_error(record.errors[field].join("，"), id: "#{field}-error")
  end

  def admin_field_error(message, id:)
    tag.div(message, class: "invalid-feedback d-block", id: id) if message
  end

  def log_action_name(action) = LOG_ACTIONS.fetch(action, action)

  def admin_list_time(time, fallback: "—")
    time ? l(time, format: "%Y-%m-%d %H:%M") : fallback
  end

  def log_subject_label(type, id)
    type = { "Department" => "科室", "Doctor" => "医生", "HospitalNoticeTemplate" => "通知模板", "Notification" => "通知记录",
      "Appointment" => "预约", "Admin" => "管理员", "User" => "患者账号", "App" => "应用", "Schedule" => "排班",
      "Poster" => "海报", "Link" => "页面配置", "Setting" => "配置" }.fetch(type, nil)
    [ type.presence, ("##{id}" if id) ].compact.join(" ").presence || "—"
  end

  def app_status_badge(status)
    color = { "active" => "success", "auditing" => "warning", "disabled" => "secondary" }.fetch(status)
    tag.span(App::STATUSES.fetch(status), class: "badge bg-#{color}-lt")
  end

  def directory_status_badge(entry)
    color = entry.enabled? ? "success" : "secondary"
    tag.span(DirectoryEntry::STATUSES.fetch(entry.status), class: "badge bg-#{color}-lt")
  end

  def interval_skip_reasons(log)
    replies = log.details["replies"] if log.details.is_a?(Hash)
    return ["已跳过回复"] unless replies.is_a?(Array) && replies.any?
    replies.map do |reply|
      reason = reply["reason"] if reply.is_a?(Hash)
      next reason if reason == "本次互动已匹配同一回复组"
      minutes = reason.to_s[/\A同一粉丝在 ([1-9]\d{0,4}) 分钟发送间隔内已触发此回复\z/, 1]
      minutes && minutes.to_i <= Notifications::SendInterval::MAX_MINUTES ? "同一粉丝在 #{minutes} 分钟发送间隔内已触发此回复" : "已跳过回复"
    end
  end

  def notification_event_label(event)
    Notifications::EventCatalog.definitions.dig(event, "label") || WechatNotificationEvent::LABELS[event] || {
      "official_account.keyword" => "关键词回复",
      "official_account.subscribe" => "关注回复",
      "official_account.scan" => "扫码回复",
      "official_account.click" => "菜单回复"
    }.fetch(event, "其他事件")
  end

  def notification_status_badge(status, label = Notification::STATES.fetch(status))
    color = { "pending" => "secondary", "sending" => "info", "sent" => "success", "failed" => "danger",
      "unknown" => "warning", "skipped" => "secondary", "partially_skipped" => "secondary" }.fetch(status)
    tag.span(label, class: "badge bg-#{color}-lt")
  end

  def configuration_source(source)
    case source
    when "系统配置", "加密数据库" then [ source, "success" ]
    when "环境变量" then [ "ENV", "success" ]
    when "Rails credentials" then [ "credentials", "success" ]
    when "默认本地", "系统默认" then [ "默认", "secondary" ]
    when "按地域生成" then [ source, "secondary" ]
    when "系统配置（解密失败）" then [ "解密失败", "danger" ]
    when "部署配置无效" then [ source, "danger" ]
    else [ "未配置", "danger" ]
    end
  end

  def configuration_placeholder(source, example:)
    label, color = configuration_source(source)
    return "已配置（#{label}），留空保留" if color == "success"
    return "解密失败，请重新填写或清除" if label == "解密失败"
    example
  end
end
