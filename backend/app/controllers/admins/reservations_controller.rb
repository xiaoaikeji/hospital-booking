module Admins
  class ReservationsController < BaseController
    include ExportSelection

    skip_before_action :refresh_storage_configuration
    before_action :require_directory_editor!, except: %i[index show]
    before_action :require_review_access!, only: %i[index show]
    before_action :load_reservation, except: %i[index show export]
    before_action :load_list_filters, only: %i[index export]

    rescue_from Appointment::InvalidOperation do |error|
      record_rejected_operation
      redirect_to reservation_path, alert: error.message, status: :see_other
    end

    def index
      readable = Appointment.readable_by_admin(current_admin)
      load_directory_options(readable)
      ids = readable.distinct.pluck(:source_appid).sort
      names = App.where(appid: ids).pluck(:appid, :nickname).to_h
      @source_options = ids.index_with { |id| names[id].presence || id }
      time_filter = ReservationTimeFilter.new(filtered_appointments)
      @time_windows = time_filter.window_options(@filters[:booking_time])
      settings = AppointmentSettings.new
      @shift_hints = AppointmentSettings::SHIFT_TIME_DEFAULTS.transform_values do |fields|
        fields.keys.map { |field| settings.shift_time(field) }.join("–")
      end
      @pagy, @reservations = pagy(:offset, time_filter.matching(@filters[:booking_time]), limit: 20)
      if @date_errors.empty? && @pagy.page > @pagy.last
        return redirect_to admins_reservations_path(@filters.merge(page: @pagy.last))
      end
      @list_context = @filters.merge(page: (@pagy.page if @pagy.page > 1)).compact
      render :index, status: :unprocessable_content if @date_errors.any?
    end

    def export
      return redirect_to admins_reservations_path(@filters), status: :see_other if @date_errors.any?

      audit = { category: "booking", action: "appointment.export", actor: current_admin, request: request }
      date_type = if @filters[:created_date_range]
        @filters[:date_range] ? "both" : "created"
      else
        "visit"
      end
      details = { filter_types: @filters.keys.map(&:to_s), date_type: date_type, selection: export_mode }.compact
      scope = ReservationTimeFilter.new(filtered_appointments).matching(@filters[:booking_time])
      records = export_selection(scope.select(*ReservationExport::COLUMNS), max_selected: ReservationExport::MAX_ROWS)
      unless records
        Log.record!(**audit, status: "failed", details: details.merge(reason: ExportSelection::INVALID))
        return redirect_to admins_reservations_path(@filters.merge(list_page_params)), alert: ExportSelection::INVALID, status: :see_other
      end

      begin
        file, count = ReservationExport.build(records)
      rescue ReservationExport::TooLarge => error
        Log.record!(**audit, status: "failed", details: details.merge(reason: error.message))
        return redirect_to admins_reservations_path(@filters.merge(list_page_params)), alert: error.message, status: :see_other
      rescue StandardError
        Log.record!(**audit, status: "failed", details: details)
        return redirect_to admins_reservations_path(@filters), alert: "名单导出失败，请重试", status: :see_other
      end
      Log.record!(**audit, details: details.merge(export_count: count))
      send_data file, filename: "预约名单-#{Date.current}.xlsx", type: ScheduleExport::CONTENT_TYPE
    end

    def destroy
      @reservation.with_lock do
        raise Appointment::InvalidOperation, "该预约仍有待办，请先核对" unless @reservation.removable?

        details = {}
        ids = @reservation.closed_refund_ids
        if ids.any?
          note = params[:settlement_note].to_s.strip
          unless params[:closed_refunds] == ids.join(",") && note.length.between?(1, 500)
            raise Appointment::InvalidOperation, "请核实已关闭的退款并填写办结说明"
          end
          details = { closed_refunds: ids, settlement_note: note }
        end
        @reservation.update!(deleted_at: Time.current)
        @reservation.record_event!("remove", source: "admin", actor: current_admin, request: request, details: details)
      end
      redirect_to admins_reservations_path(list_filters), notice: "已移除预约", status: :see_other
    end

    def show
      Appointment.transaction(isolation: :repeatable_read) do
        @reservation = Appointment.readable_by_admin(current_admin).with_order_no(params[:order_no]).take!
        events = Log.where(target_type: "Appointment", target_id: @reservation.id, category: "booking",
          status: %w[started success], action: Admins::RecordHistoryHelper::APPOINTMENT_EVENTS.keys).order(created_at: :desc, id: :desc)
        @events_pagy, page = pagy(:offset, events, limit: 20, page_key: "events_page")
        @events = page.to_a
      end
      @list_context = detail_context
      items = @reservation.readable_refund_items
      @editable = current_admin.maintain_booking_directory? && !@reservation.deleted_at? && items == @reservation.refund_items
      @reservation.refund_data = { "items" => items }
      @reservation.readonly!
      @refund_by_id = items.index_by { |item| item["id"] }.except(nil)
      admin_ids = items.filter_map { |item| item["requested_by_id"] if item["requested_by_type"] == "Admin" }
      admin_ids.concat(items.filter_map { |item| item["reviewed_by_admin_id"] })
      @refund_admins = Admin.where(id: admin_ids.uniq).index_by(&:id)
      @payment_cancellation = @reservation.payment_data["staff_cancellation"]
      @cancelling_admin = Admin.find_by(id: @payment_cancellation["admin_id"]) if @payment_cancellation
    end

    def cancel_pending_payment
      input = params.expect(payment_cancellation: [ :reason ])
      service = Appointments::Payment.new(@reservation, source: "admin", actor: current_admin, request: request)
      service.request_cancel!(reason: input[:reason])
      service.reconcile!

      notice = case @reservation.payment_status
      when "closed" then "待支付预约已取消"
      when "paid" then "微信已确认收款，原预约已保留，请使用「医院退号」办理退款"
      else "取消申请已受理，正在核实微信支付结果"
      end
      redirect_to reservation_path, notice: notice, status: :see_other
    end

    def complete
      if refund_service.complete_visit!(confirmed_return_id: params[:confirmed_return_id]) == :confirmation_required
        flash[:reconfirm_visit] = @reservation.order_no
        return redirect_to reservation_path, status: :see_other
      end
      redirect_to reservation_path, notice: "已登记就诊", status: :see_other
    end

    def return_booking
      request_refund("cancel")
    end

    def refund_difference
      request_refund("admin_refund")
    end

    def review_refund
      input = params.expect(refund: %i[decision note confirmed_available])
      service = refund_service
      service.review!(params[:refund_record_id], decision: input[:decision], note: input[:note],
        confirmed_available: input[:confirmed_available])
      service.reconcile!(params[:refund_record_id]) if input[:decision] == "approve"
      redirect_to reservation_path, notice: "审核结果已保存", status: :see_other
    end

    def sync_refund
      refund_service.sync!(params[:refund_record_id])
      redirect_to reservation_path, notice: "已核对微信退款状态", status: :see_other
    end

    private

    def require_review_access!
      require_directory_editor! if params[:refund_status] == "patient_cancel"
    end

    def record_rejected_operation
      event = { "destroy" => "remove", "review_refund" => "refund_review", "return_booking" => "hospital_refund",
        "refund_difference" => "hospital_refund", "complete" => "complete",
        "cancel_pending_payment" => "payment_close_requested" }[action_name]
      return unless event

      details = case action_name
      when "refund_difference" then { kind: "admin_refund" }
      when "return_booking" then { kind: "cancel" }
      when "review_refund"
        item = @reservation.refund_items.find { |row| row["id"].to_s == params[:refund_record_id] }
        item ? { refund_record_id: item["id"], refund_no: item["refund_no"], kind: item["kind"] } : {}
      else {}
      end
      @reservation.record_event!(event, source: "admin", actor: current_admin, request: request, status: "failed", details: details)
    rescue ActiveRecord::ActiveRecordError
      Rails.logger.warn("预约失败审计未能写入")
    end

    def load_reservation
      @reservation = Appointment.current.with_order_no(params[:order_no]).take!
    end

    def request_refund(kind)
      input = params.expect(refund: %i[idempotency_key reason amount confirmed_available])
      service = refund_service
      id = service.request!(kind: kind, key: input[:idempotency_key], reason: input[:reason], amount: input[:amount],
        confirmed_available: input[:confirmed_available])
      service.reconcile!(id)
      redirect_to reservation_path, notice: "医院退款处理结果已更新", status: :see_other
    end

    def refund_service = Appointments::Refunds.new(@reservation, source: "admin", actor: current_admin, request: request)
    def reservation_path = admins_reservation_path(@reservation.order_no, detail_context)

    def detail_context
      ledger = params[:ledger].presence_in(%w[payments refunds]) if current_admin.view_financial_records?
      return list_filters.merge(params.permit(:page).to_h.symbolize_keys) unless ledger

      input = params[:filters]
      return { ledger: ledger } unless input.is_a?(ActionController::Parameters)

      filters = {}
      q = input[:q]
      filters[:q] = q.strip if q.is_a?(String) && q.strip.match?(/\A[[:alnum:]_-]{1,80}\z/)
      filters[:status] = input[:status] if ledger == "refunds" && Appointment::REFUND_ITEM_LABELS.key?(input[:status])
      filters[:page] = input[:page] if input[:page].to_s.match?(/\A[1-9]\d{0,8}\z/)
      date = input[:date_range]
      filters[:date_range] = date if date.is_a?(String) && date.present? && valid_ledger_date?(date)
      { ledger: ledger, filters: filters }
    end

    def valid_ledger_date?(date)
      range = list_date_range(date)
      range.begin.nil? || range.end.nil? || range.begin <= range.end
    rescue ActionController::BadRequest
      false
    end

    def load_list_filters
      @filters = list_filters
      @date_errors = {}
      @date_ranges = {}
      @filters.slice(:date_range, :created_date_range).each do |field, input|
        range = list_date_range(input.to_s.tr("至", "–"))
        if range.begin && range.end && range.begin > range.end
          @date_errors[field] = "结束日期不能早于开始日期"
        else
          @date_ranges[field] = range
        end
      rescue ActionController::BadRequest
        @date_errors[field] = "请输入有效日期，例如 2026-12-02 或 2026-12-02 至 2026-12-16"
      end
    end

    def list_filters
      dates = params.permit(:date_range, :created_date_range).to_h.symbolize_keys.compact_blank
      if dates[:date_range].blank? && (range = legacy_period)
        dates[:date_range] = [ range.begin, range.end ].uniq.join(" – ")
      end
      if params[:date_type] == "created" && dates[:date_range]
        dates[:created_date_range] ||= dates.delete(:date_range)
      end
      refund_status = params[:refund_status].presence_in(Appointment::REFUND_LABELS.keys - [ "none" ])
      refund_status ||= "requested" if params[:tab] == "refund_reviews"
      removed = params[:visibility] == "removed"
      status = params[:status].presence_in(Appointment::STATUS_LABELS.keys + Appointment::ROSTER_LABELS.keys)
      status = nil if removed && Appointment::ROSTER_LABELS.key?(status)
      refund_status = "patient_cancel" if !removed && params[:refund_status] == "patient_cancel"
      {
        booking_time: (params[:booking_time] if ReservationTimeFilter.valid?(params[:booking_time])),
        **dates,
        status: status,
        refund_status: refund_status,
        department_id: department_filter,
        doctor_id: (params[:doctor_id].to_i if params[:doctor_id].is_a?(String) && params[:doctor_id].match?(/\A[1-9]\d{0,17}\z/)),
        source_appid: (params[:source_appid].presence if params[:source_appid].is_a?(String) && params[:source_appid].size <= 100),
        visibility: params[:visibility].presence_in(%w[removed]),
        q: (params[:q].strip.first(40).presence if params[:q].is_a?(String))
      }.compact
    end

    def department_filter
      value = params[:department_id]
      return value if value == "unverified" || (value.is_a?(String) && value.start_with?("path:"))

      value.to_i if value.is_a?(String) && value.match?(/\A[1-9]\d{0,17}\z/)
    end

    # Both older split snapshots and newer complete paths occur in the roster.
    BOOKED_PATH = "concat_ws(' → ', booked_parent_name, department_name)".freeze

    def load_directory_options(records)
      roots = Department.where(parent_id: nil).or(Department.where(id: records.select(:booked_department_id)))
        .order(:name, :id).pluck(:id, :name).to_h
      paths = records.distinct.pluck(:booked_department_id, Arel.sql(BOOKED_PATH))
      historic_roots = paths.group_by(&:first)
      @department_options = roots.to_h do |id, name|
        aliases = historic_roots.fetch(id, []).map { |_, path| path.partition(" → ").first }
        [ id, ([ name ] + aliases).uniq.sort.join(" / ") ]
      end
      paths.sort_by(&:last).each do |id, path|
        @department_options["path:#{path}"] = path unless path == roots[id]
      end
      @department_options["unverified"] = "原科室待核实" if paths.any? { |id, _| id.nil? }

      names = Doctor.for_appointment_filter(records).order(:name, :id).pluck(:id, :name).to_h
      snapshots = records.distinct.order(:doctor_name).pluck(:doctor_id, :doctor_name).group_by(&:first)
      @doctor_options = (names.keys | snapshots.keys).to_h do |id|
        [ id, ([ names[id] ] + snapshots.fetch(id, []).map(&:last)).compact.uniq.join(" / ") ]
      end
    end

    def list_scope = @filters[:visibility] == "removed" ? Appointment.where.not(deleted_at: nil) : Appointment.current

    def legacy_period
      today = Date.current
      case params[:period]
      when "today" then today..today
      when "tomorrow" then today.tomorrow..today.tomorrow
      when "week" then (today - 6)..today
      end
    end

    def filtered_appointments
      return Appointment.none if @date_errors.any?

      roster = Appointment::ROSTER_LABELS.key?(@filters[:status])
      records = list_scope.merge(Appointment.readable_by_admin(current_admin))
      records = roster ? records.clinic_roster(@filters[:status]).by_daily_number : records.newest_first
      records = records.where(appointment_date: @date_ranges[:date_range]) if @date_ranges[:date_range]
      if (dates = @date_ranges[:created_date_range])
        records = records.where("created_at >= ?", dates.begin.in_time_zone) if dates.begin
        records = records.where("created_at < ?", dates.end.tomorrow.in_time_zone) if dates.end
      end
      records = records.where(@filters.slice(:doctor_id, :source_appid))
      records = records.where(status: @filters[:status]) if @filters[:status] && !roster
      if (department_id = @filters[:department_id])
        if department_id.to_s.start_with?("path:")
          records = records.where("#{BOOKED_PATH} = ?", department_id.delete_prefix("path:"))
        else
          records = records.where(booked_department_id: department_id == "unverified" ? nil : department_id)
        end
      end
      if @filters[:refund_status] == "patient_cancel"
        records = records.patient_cancel_reviews
      elsif @filters[:refund_status] == "requested"
        records = records.where("appointments.refund_data @> ?", { items: [ { status: "requested" } ] }.to_json)
      elsif @filters[:refund_status]
        records = records.where(refund_status: @filters[:refund_status])
      end
      if (query = @filters[:q])
        term = ActiveRecord::Relation::QueryAttribute.new("q", "%#{Appointment.sanitize_sql_like(query)}%", ActiveRecord::Type::String.new)
        bind = Arel::Nodes::BindParam.new(term)
        predicates = %i[order_no legacy_order_no patient_name patient_mobile].map { |field| Appointment.arel_table[field].matches(bind) }
        if (dates = @date_ranges[:date_range]) && query.match?(/\A[1-9]\d{0,8}\z/)
          predicates << Appointment.arel_table[:daily_number].eq(query.to_i) if dates.begin == dates.end
        end
        records = records.where(predicates.reduce(&:or))
      end
      records
    end
  end
end
