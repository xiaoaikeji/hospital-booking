module Admins
  class DoctorsController < DirectoryEntriesController
    include ExportSelection

    ENTRY_MODEL = Doctor
    ENTRY_TITLE = "医生资料"
    ENTRY_LABEL = "医生"
    REMOVE_FAILURE = "医生未移除，请重试"

    before_action(only: %i[destroy export_schedule update_weekly_schedule]) { require_directory_editor! }
    before_action(only: :index) { @department_options = Department.where(parent_id: nil).ordered.pluck(:name, :id) }

    WEEKLY_INPUT = Schedule::WEEKDAYS.keys.map(&:to_s).index_with { [ :enabled, *ScheduleEditor::FIELDS ] }.freeze

    class StaleProfile < StandardError; end

    def show
      @weekly_rules = @entry.schedules.weekly.active.order(:id).group_by(&:weekday)
      today = Date.current
      @upcoming_adjustments = @entry.schedules.active.where(start_date: today...(today + 30.days))
        .where("end_date = start_date").order(:start_date, :id).group_by(&:start_date)
      @night_enabled = Schedule.night_enabled?
      super
    end

    def update
      @form_revision = params.dig(:doctor, :revision).to_s
      super
    rescue StaleProfile
      @entry.reload
      @weekly_fields = @weekly_revision = @form_revision = nil
      reason = @schedule_editor&.stale? ? ScheduleEditor::STALE : "医生资料已变化，已显示最新资料，请核对后重新保存"
      @entry.errors.add(:base, reason)
      audit(:update, status: "failed", reason: reason)
      render_form(:edit, status: :conflict)
    end

    def destroy
      Doctor.transaction(requires_new: true) do
        @entry = entry_scope.lock.find(params[:id])
        @entry.update!(deleted_at: Time.current)
        audit(:destroy, fields: [ "deleted_at" ])
      end
      redirect_to directory_path, notice: "医生已移除", status: :see_other
    rescue ActiveRecord::RecordNotFound
      raise
    rescue ActiveRecord::ActiveRecordError
      audit(:destroy, status: "failed", reason: REMOVE_FAILURE)
      redirect_to directory_path, alert: REMOVE_FAILURE, status: :see_other
    end

    def update_weekly_schedule
      read_weekly_form
      @entry = entry_scope.find(params[:id])
      @entry.with_lock do
        save_weekly_form(:update)
        render json: { revision: schedule_editor.weekly_revision, message: schedule_editor.notice("每周排班已保存") }
      rescue StaleProfile
        revision, fields = schedule_editor.weekly_form
        render json: { revision: revision, fields: fields, message: ScheduleEditor::STALE }, status: :conflict
      rescue ActiveRecord::RecordInvalid => error
        render json: { message: error.record.errors.full_messages.to_sentence }, status: :unprocessable_content
      end
    end

    def export_schedule
      filters = list_filters
      month = export_month(params[:month])
      details = { schedule_month: month&.strftime("%Y-%m"), selection: export_mode, name_filtered: filters.key?(:q),
        department_id: filters[:department_id], doctor_status: DirectoryEntry::STATUSES[filters[:status]],
        display_on_homepage: (filters[:display_on_homepage] == "1" if filters.key?(:display_on_homepage)) }.compact
      return export_failed(filters, details, ScheduleExport::INVALID_MONTH) unless month

      begin
        doctors = export_selection(list_scope(filters.except(:sort)).ordered)
        return export_failed(filters, details, ExportSelection::INVALID) unless doctors

        file, row_count = ScheduleExport.new(doctors, month).build
      rescue StandardError => error
        Rails.logger.error { "Schedule export failed (#{error.class.name})" }
        return export_failed(filters, details, ScheduleExport::FAILURE)
      end

      audit_export(details.merge(row_count:))
      send_data file, filename: "排班-#{details[:schedule_month]}.xlsx", type: ScheduleExport::CONTENT_TYPE
    end

    private

    def entry_scope = Doctor.current
    def image_label = "头像"
    def upload_purpose = :doctor_portrait
    def permitted_fields = super + [ :revision, :main_title, :good_in, :introduction, :fee, :display_on_homepage, department_ids: [] ]

    def list_filters
      query = params[:q].strip.presence if params[:q].is_a?(String)
      department_id = params[:department_id]
      department_id = department_id.to_i if department_id.is_a?(String) && /\A[1-9][0-9]{0,18}\z/.match?(department_id)
      department_id = nil unless department_id.is_a?(Integer) && department_id.between?(1, 2**63 - 1)
      homepage = params[:display_on_homepage].presence_in(%w[0 1])
      sort = params[:sort].presence_in(Doctor::FEE_SORT_DIRECTIONS.keys)
      super.merge(q: query, department_id: department_id, display_on_homepage: homepage, sort: sort).compact
    end

    def list_scope(filters)
      rows = super.includes(:departments)
      rows = rows.named_like(filters[:q]) if filters[:q]
      rows = rows.in_department(filters[:department_id]) if filters[:department_id]
      if filters.key?(:display_on_homepage)
        rows = rows.where(display_on_homepage: filters[:display_on_homepage] == "1")
      end
      rows.by_fee(filters[:sort])
    end

    def export_month(value)
      return Date.current.beginning_of_month if value.nil? || value == ""
      return unless value.is_a?(String) && /\A[0-9]{4}-(?:0[1-9]|1[0-2])\z/.match?(value) && value.to_i.positive?

      Date.iso8601("#{value}-01")
    end

    def export_failed(filters, details, reason)
      audit_export(details.merge(reason:), status: "failed")
      redirect_to directory_path(**filters.merge(list_page_params)), alert: reason, status: :see_other
    end

    def audit_export(details, status: "success")
      Log.record!(category: "booking", action: "schedule.export", actor: current_admin, request: request, status: status, details: details)
    end

    def entry_details
      { "职称" => @entry.main_title, "所属科室" => @entry.department_names,
        "挂号费" => "#{@entry.fee_in_yuan} 元", "首页推荐" => (@entry.display_on_homepage? ? "是" : "否"),
        "擅长" => @entry.good_in, "简介" => @entry.introduction }
    end

    def form_options
      @selected_department_ids = @submitted_attributes&.[](:department_ids) || @entry.department_ids

      @department_options = Department.where(parent_id: nil).ordered.map do |root|
        [ root.enabled? ? root.name : "#{root.name}（已停用）", root.id ]
      end
      prepare_weekly_form
    end

    def prepare_weekly_form
      settings = AppointmentSettings.new
      @night_enabled = settings.night_enabled?
      @editable = true
      @default_capacity_hint = "默认：#{settings.default_capacity}"
      if settings.time_slot_booking?
        @slot_limits = ScheduleCalendar::SHIFT_LABELS.keys.index_with { |shift| settings.time_slot_capacity(shift) }
      end
      revision, stored = schedule_editor.weekly_form
      @weekly_revision ||= revision
      @weekly_fields ||= stored
    end

    def schedule_editor
      @schedule_editor ||= ScheduleEditor.new(doctor: @entry, actor: current_admin, request: request)
    end

    def saved_notice = @schedule_editor ? @schedule_editor.notice(super) : super

    def save_entry(action, mode)
      read_weekly_form if params.key?(:weekly_schedule)
      super
    end

    def read_weekly_form
      @weekly_fields = params.expect(weekly_schedule: [ WEEKLY_INPUT ]).to_h
      @weekly_revision = params[:weekly_revision].to_s
    end

    def persist_entry(action, attributes, **options)
      super do
        save_weekly_form(action) if @weekly_fields
      end
    end

    def save_weekly_form(action)
      unless @weekly_fields.keys.sort == WEEKLY_INPUT.keys.sort
        @entry.errors.add(:base, "请核对完整的每周排班")
        raise ActiveRecord::RecordInvalid.new(@entry)
      end
      shifts = @weekly_fields.to_h do |weekday, fields|
        case fields[:enabled]
        when "0"
          shift = fields.slice(:night).transform_values { "0" }
        when "1"
          shift = fields.except(:enabled)
          if shift[:time_slot].blank? && shift[:night] != "1"
            @entry.errors.add(:base, "#{Schedule::WEEKDAYS.fetch(weekday.to_i)}：请选择出诊班次")
            raise ActiveRecord::RecordInvalid.new(@entry)
          end
        else
          raise ActionController::BadRequest
        end
        [ weekday, shift ]
      end
      revision = action == :create ? schedule_editor.weekly_revision : @weekly_revision
      return if schedule_editor.save_weekly(shifts, revision: revision)
      raise StaleProfile if schedule_editor.stale?

      schedule_editor.errors.full_messages.each { |message| @entry.errors.add(:base, message) }
      raise ActiveRecord::RecordInvalid.new(@entry)
    end

    def entry_attributes(attributes) = attributes.except(:department_ids, :revision)

    def assign_entry_attributes(attributes)
      raise StaleProfile if @entry.persisted? && @form_revision != @entry.edit_revision

      fields = super
      return fields unless attributes.key?(:department_ids)

      submitted = attributes[:department_ids].compact_blank.map(&:to_s).uniq
      departments = Department.where(parent_id: nil, id: submitted).order(:id).lock("FOR SHARE").to_a
      unless departments.map { |department| department.id.to_s }.sort == submitted.sort
        @entry.errors.add(:department_ids, "请选择有效的一级科室")
        raise ActiveRecord::RecordInvalid.new(@entry)
      end

      if @entry.department_ids.sort != departments.map(&:id).sort
        @entry.departments = departments
        fields << "department_ids"
      end
      fields
    end

    def audit_update_fields(fields)
      super
      if fields.delete("fee")
        audit(:change_fee, fields: [ "fee" ], fee: @entry.fee_in_yuan)
      end
    end

    def audit(action, status: "success", **details)
      if details[:fields]&.include?("display_on_homepage")
        details[:display_on_homepage] = @entry.display_on_homepage?
      end
      super(action, status:, **details)
    end
  end
end
