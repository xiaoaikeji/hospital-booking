module Admins
  class ComponentsController < BaseController
    GROUPS = {
      "组件样式" => {
        "media" => "图片与附件",
        "forms" => "输入与校验",
        "selection" => "选择与开关",
        "records" => "状态与分页",
        "filters_export" => "筛选与导出",
        "messages" => "消息编排",
        "feedback" => "反馈与加载",
        "containers" => "导航与容器",
        "actions" => "操作与确认"
      },
      "页面示例" => { "page_actions" => "页面操作", "list_examples" => "列表规范", "workspaces" => "业务工作区" },
      "组件草稿" => { "drafts" => "通知与任务监控" }
    }.freeze

    SampleAccount = Data.define(:id, :display_name)
    SampleReplies = Data.define(:revision, :replies)
    SampleMenu = Data.define(:buttons, :pending_buttons, :observed_buttons, :revision)
    WORKSPACES = { "charts" => "趋势图表", "schedule" => "排班月历", "wechat" => "公众号菜单",
                   "location" => "位置与跳转", "poster" => "海报画布", "refund" => "退款核对", "sharing" => "应用分组" }.freeze

    USER_EXAMPLE_FILTERS = {
      status: { "active" => "正常", "disabled" => "已停用" },
      source: { "mini_program" => "小程序", "phone" => "电话登记", "store" => "门店登记", "import" => "批量导入" },
      period: { "today" => "今日", "week" => "近7天", "month" => "近30天" },
      tag: { "new" => "新用户", "returning" => "回头客", "vip" => "VIP用户" }
    }.freeze

    def index
      @groups = GROUPS
      @tab = params[:tab].presence_in(GROUPS.values.flat_map(&:keys)) || "media"
      @preview_date = Time.current.in_time_zone("Asia/Shanghai").to_date
      @service_options = ReservationPreviewsController::SERVICES
      @clipboard_available = request.ssl? || %w[localhost 127.0.0.1 ::1].include?(request.host)
      @pagination_example, = pagy(Array.new(65), page: 2) if @tab == "records"
      if @tab == "feedback"
        @error_example = Admin.new
        @error_example.errors.add(:base, "请至少保留一个启用的超级管理员。")
      end
      @images = [
        { id: 1, key: "room", asset: "admins/components/room.jpg", title: "门店环境" },
        { id: 2, key: "workspace", asset: "admins/components/workspace.jpg", title: "服务封面" },
        { id: 3, key: "team", asset: "admins/components/team.jpg", title: "团队介绍" }
      ]
      @records = [
        { id: 1, name: "陈女士", mobile: "13800006218", service: "初次咨询", amount: "180.00", status: "待确认", status_key: "pending", color: "orange" },
        { id: 2, name: "李先生", mobile: "13800006291", service: "专业护理", amount: "380.00", status: "已确认", status_key: "confirmed", color: "primary" },
        { id: 3, name: "张女士", mobile: "13800006364", service: "深度体验", amount: "580.00", status: "已完成", status_key: "completed", color: "success" }
      ]
      if @tab == "list_examples"
        prepare_list_example
        render :index, status: :unprocessable_content if @date_errors.present?
      end
      if @tab == "filters_export"
        prepare_export_example
      elsif @tab == "messages"
        @sample_replies = SampleReplies.new("sample", { "welcome" => { "name" => "欢迎语" }, "directions" => { "name" => "来院路线" } })
      elsif @tab == "workspaces"
        @workspace = params[:example].presence_in(WORKSPACES.keys) || "charts"
        prepare_workspace
      end
    end

    private

    def prepare_export_example
      @sample_accounts = [ SampleAccount.new("east", "东院"), SampleAccount.new("west", "西院") ]
      @selected_account = @sample_accounts.find { |account| account.id == params[:account] } || @sample_accounts.first
      @selected_app = @sample_accounts.find { |app| app.id == params[:mini] }
      @windows = ReservationTimeFilter::WINDOWS.select { |window| %w[08:00 08:30 09:00].include?(window.first(5)) }
      @selected_window = params[:booking_time].presence_in(@windows)
      @fee_sort = params[:sort].presence_in(%w[fee_asc fee_desc])
      rows = @records.zip(@windows, [1000, 1001, 1050], %w[east west east]).map do |record, window, cents, mini|
        record.merge(window: window, cents: cents, mini: mini)
      end
      @export_records = rows.select do |row|
        (@selected_account.id == "east" || row[:id] == 2) &&
          (!@selected_app || @selected_app.id == row[:mini]) && (!@selected_window || @selected_window == row[:window])
      end
      @export_records.sort_by! { |row| @fee_sort == "fee_desc" ? -row[:cents] : row[:cents] } if @fee_sort
    end

    def prepare_workspace
      case @workspace
      when "schedule"
        @entry = Doctor.new
        @editable = @night_enabled = true
        @weekly_fields = { "1" => { time_slot: "AM", capacity: 10 } }
        @default_capacity_hint = "沿用医院设置"
        @month = @preview_date.beginning_of_month
        requested = params[:month].to_s
        if requested.match?(/\A[1-9]\d{3}-(?:0[1-9]|1[0-2])\z/)
          @month = Date.iso8601("#{requested}-01")
        end
        @days = @month.all_month.to_h do |date|
          shift = { time_slot: "AM", label: "上午", total: 10, remaining: date.day.even? ? 3 : 0,
                    cutoff_at: date.in_time_zone.change(hour: 12).to_i * 1000 }
          [ date.iso8601, { adjusted: date.day == 10, off: date.sunday?, shifts: date.wday.in?(1..5) ? [ shift ] : [] } ]
        end
      when "wechat"
        @app = App.new(id: -1, nickname: "示例医院", appid: "sample_official")
        @replies = {}
        @targets = []
        submitted = [{ "name" => "门诊服务", "sub_button" => [{ "name" => "医院介绍", "type" => "text", "value" => "欢迎来院", "legacy" => true }] }]
        observed = submitted.deep_dup
        observed.first["name"] = "就医服务"
        @menu = SampleMenu.new(observed, submitted, observed, "sample")
      when "location"
        @link = Link.new(link_type: "page", params: {})
      end
    end

    def prepare_list_example
      @list_examples = { "toolbars" => "完整列表", "empty" => "空列表", "single" => "单条记录", "logs" => "操作日志筛选" }
      @list_example = params[:example].presence_in(@list_examples.keys) || "toolbars"
      return prepare_toolbar_example if @list_example == "toolbars"

      @list_options = @list_example == "logs" ? { operation: AdminsHelper::LOG_ACTIONS } : USER_EXAMPLE_FILTERS
      @list_filters = @list_options.to_h { |key, options| [ key, params[key].presence_in(options.keys) ] }.compact
      @list_query = params[:q].to_s.strip

      records = case @list_example
      when "single"
        [ @records.first.merge(status: "active", source: "mini_program", period: "today", tag: "new", date: "#{@preview_date} 09:15") ]
      when "logs"
        [ { id: 1, name: "示例管理员", operation: "admin.sign_in", date: "#{@preview_date} 09:15" } ]
      else
        []
      end
      if @list_example == "logs"
        @date_range = params.permit(:date_range)[:date_range].presence
        records = [] unless list_filter_days(@date_range)&.cover?(@preview_date)
      end
      query = @list_query.downcase
      @list_records = records.select do |record|
        @list_filters.all? { |key, value| record[key] == value } &&
          record.values_at(:id, :name, :mobile).any? { |value| value.to_s.downcase.include?(query) }
      end
    end

    def prepare_toolbar_example
      @toolbar_status_options = ReservationPreviewsController::STATUSES.transform_values(&:first)
      @toolbar_status = params[:status].presence_in(@toolbar_status_options.keys)
      @toolbar_query = params[:q].to_s.strip
      @toolbar_ranges = params.permit(:date_range, :created_date_range).to_h.symbolize_keys.compact_blank
      date_limits = list_date_ranges(@toolbar_ranges)
      return if @date_errors.any?

      notes = [
        "客户希望先电话确认到店路线和停车位置，预计提前十分钟抵达。如果当天排期有调整，请在出发前联系客户确认新的服务时间，并提醒随行家属带齐预约所需资料。",
        "预约前需要电话确认。",
        "已确认服务内容。"
      ]

      @toolbar_records = @records.each_with_index.filter_map do |record, index|
        appointment = (@preview_date + index).in_time_zone.change(hour: 14, min: 30)
        created = (@preview_date - index - 1).in_time_zone.change(hour: 9, min: 15)
        name = index == 1 ? "李先生的周末门店体验预约账号" : record[:name]
        next if @toolbar_status && @toolbar_status != record[:status_key]
        number = "#{created.strftime('%y%m%d')}#{format('%06d', record[:id])}"
        next unless [ number, name, record[:mobile] ].any? { |value| value.include?(@toolbar_query) }

        dates = { date_range: appointment.to_date, created_date_range: created.to_date }
        next unless date_limits.all? { |field, range| range.cover?(dates.fetch(field)) }

        record.merge(name: name, date: appointment.strftime("%Y-%m-%d %H:%M"), created_date: created.strftime("%Y-%m-%d %H:%M"),
          number: number, note: notes.fetch(index),
          avatar: "admins/components/staff-#{record[:id]}.jpg", cover: @images.fetch(index).fetch(:asset))
      end
    end
  end
end
