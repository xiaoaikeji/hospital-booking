module Admins
  class DoctorsController < DirectoryEntriesController
    include ExportSelection

    ENTRY_MODEL = Doctor
    ENTRY_TITLE = "医生资料"
    ENTRY_LABEL = "医生"
    REMOVE_FAILURE = "医生未移除，请重试"

    before_action(only: %i[destroy export_schedule]) { require_directory_editor! }
    before_action(only: :index) { @department_options = Department.where(parent_id: nil).ordered.pluck(:name, :id) }

    class StaleProfile < StandardError; end

    def update
      @form_revision = params.dig(:doctor, :revision).to_s
      super
    rescue StaleProfile
      @form_revision = nil
      reason = "医生资料已变化，已显示最新资料，请核对后重新保存"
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

    def export_schedule
      filters = list_filters
      month = export_month(params[:month])
      details = { schedule_month: month&.strftime("%Y-%m"), name_filtered: filters.key?(:q),
        department_id: filters[:department_id], doctor_status: DirectoryEntry::STATUSES[filters[:status]],
        display_on_homepage: (filters[:display_on_homepage] == "1" if filters.key?(:display_on_homepage)) }.compact
      return export_failed(filters, details, ScheduleExport::INVALID_MONTH) unless month
      details[:selection] = "selected" if params[:export_scope] == "selected"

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
      rows = super.includes(departments: :parent)
      rows = rows.named_like(filters[:q]) if filters[:q]
      rows = rows.in_department([ filters[:department_id], *Department.where(parent_id: filters[:department_id]).ids ]) if filters[:department_id]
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

      groups = Department.ordered.group_by(&:parent_id)
      legacy_ids = @entry.department_ids
      @department_options = groups.fetch(nil, []).flat_map do |root|
        options = []
        if legacy_ids.include?(root.id)
          options << [ "#{root.name}（原一级关联）", root.id ]
        end
        groups.fetch(root.id, []).each do |disease|
          label = "#{root.name} / #{disease.name}"
          label += "（已停用）" unless root.enabled? && disease.enabled?
          options << [ label, disease.id ]
        end
        options
      end
    end

    def entry_attributes(attributes) = attributes.except(:department_ids, :revision)

    def assign_entry_attributes(attributes)
      raise StaleProfile if @entry.persisted? && @form_revision != @entry.edit_revision

      fields = super
      return fields unless attributes.key?(:department_ids)

      submitted = attributes[:department_ids].compact_blank.map(&:to_s).uniq
      departments = Department.where(id: submitted).to_a
      unless departments.map { |department| department.id.to_s }.sort == submitted.sort
        @entry.errors.add(:department_ids, "请选择有效的科室")
        raise ActiveRecord::RecordInvalid.new(@entry)
      end

      if departments.any? { |d| !d.parent_id && !@entry.department_ids.include?(d.id) }
        @entry.errors.add(:department_ids, "请选择科室下的二级病种")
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
