module Admins
  class SystemSettings::AppointmentController < BaseController
    before_action :require_super_admin!, :refresh_storage_configuration
    before_action { @settings = AppointmentSettings.new }

    def edit
      if params[:tab] == "communication"
        return redirect_to edit_admins_system_settings_appointment_path(tab: "reminder")
      end

      @tab = AppointmentSettings::TAB_FIELDS.key?(params[:tab]) ? params[:tab] : "booking"
    end

    def update
      tab = params[:tab]
      return head :bad_request if tab && !AppointmentSettings::TAB_FIELDS.key?(tab)

      @tab = tab || "booking"
      fields = tab ? AppointmentSettings::TAB_FIELDS.fetch(tab) : AppointmentSettings::FIELDS
      input = params.expect(appointment: [ :revision, *fields ])
      if @settings.save(input, actor: current_admin, request: request, tab: tab)
        redirect_to edit_admins_system_settings_appointment_path(tab: tab), notice: "预约设置已保存", status: :see_other
      else
        render :edit, status: :unprocessable_content
      end
    end
  end
end
