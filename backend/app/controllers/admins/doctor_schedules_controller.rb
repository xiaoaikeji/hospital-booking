module Admins
  class DoctorSchedulesController < BaseController
    skip_before_action :refresh_storage_configuration
    before_action :require_directory_editor!, except: %i[show clock]
    before_action :load_doctor
    helper_method :calendar_month, :schedule_path

    def show
      if params[:tab] == "weekly"
        path = current_admin.maintain_booking_directory? ? :edit_admins_doctor_path : :admins_doctor_path
        return redirect_to public_send(path, @doctor, **helpers.directory_list_context, anchor: "weekly-schedule")
      end

      if request.xhr? || params.key?(:date) || params[:tab] == "date"
        @date = parse_date(params[:date])
        @date_error = params.key?(:date) && @date.nil?
        @date_input = params[:date].to_s if @date_error
        @date ||= Date.current
        render_adjustment(status: @date_error ? :unprocessable_content : :ok)
      else
        render_calendar
      end
    end

    def clock
      render json: { server_time: (Time.current.to_r * 1000).to_i }
    end

    def update_date_adjustment
      @date = required_date
      @date_fields = params.expect(date_adjustment: ScheduleEditor::FIELDS).to_h
      if @editor.save_date(@date, @date_fields, revision: params[:revision])
        adjustment_saved("日期调整已保存")
      else
        render_failed_adjustment
      end
    end

    def revoke_date_adjustment
      @date = required_date
      if @editor.revoke_date(@date, revision: params[:revision])
        adjustment_saved("日期调整已撤销")
      else
        render_failed_adjustment
      end
    end

    private

    def adjustment_saved(message)
      message = @editor.notice(message)
      return redirect_to schedule_path(date: @date), notice: message, status: :see_other unless request.xhr?

      day = ScheduleCalendar.new([ @doctor.id ], @date..@date).day_availability(@doctor.id, @date, include_times: true)
      render json: { message: message, date: @date.iso8601, day: day }
    end

    def render_failed_adjustment
      if @editor.stale?
        @date_fields = nil
        render_adjustment(status: :conflict)
      else
        @schedule_revision = params[:revision]
        render_adjustment(status: :unprocessable_content)
      end
    end

    def load_doctor
      @doctor = Doctor.current.find(params[:doctor_id])
      @editor = ScheduleEditor.new(doctor: @doctor, actor: current_admin, request: request)
    end

    def parse_date(value)
      return unless value.is_a?(String) && /\A[0-9]{4}-[0-9]{2}-[0-9]{2}\z/.match?(value)

      date = Date.iso8601(value)
      date if date.year.positive?
    rescue Date::Error
      nil
    end

    def required_date
      parse_date(params.expect(:date)) || raise(ActionController::BadRequest, "请选择有效日期")
    end

    def calendar_month
      @calendar_month ||= parse_date("#{params[:month]}-01") || (@date || Date.current).beginning_of_month
    end

    def schedule_path(date: nil, month: calendar_month)
      admins_doctor_schedule_path(@doctor, **helpers.directory_list_context, date: date&.iso8601, month: month.strftime("%Y-%m"))
    end

    def render_adjustment(status:)
      @editable = current_admin.maintain_booking_directory?
      @appointment_settings = AppointmentSettings.new
      @night_enabled = @appointment_settings.night_enabled?
      @default_capacity_hint = "默认：#{@appointment_settings.default_capacity}"
      if @appointment_settings.time_slot_booking?
        @slot_limits = ScheduleCalendar::SHIFT_LABELS.keys.index_with { |shift| @appointment_settings.time_slot_capacity(shift) }
      end
      @schedule_revision ||= @editor.date_revision(@date)
      @day = ScheduleCalendar.new([ @doctor.id ], @date..@date, settings: @appointment_settings).day(@doctor.id, @date)
      @date_fields ||= ScheduleEditor.shift_fields(@day.shifts)
      if request.xhr?
        render partial: "admins/doctor_schedules/date_adjustment", status: status
      else
        render_calendar(status: status)
      end
    end

    def render_calendar(status: :ok)
      @appointment_settings ||= AppointmentSettings.new
      load_calendar
      render :show, status: status
    end

    def load_calendar
      @calendar_now = Time.current
      @today = @calendar_now.to_date
      dates = calendar_month.all_month
      calendar = ScheduleCalendar.new([ @doctor.id ], dates, settings: @appointment_settings)
      @calendar_days = dates.to_h do |date|
        [ date.iso8601, calendar.day_availability(@doctor.id, date, include_times: true) ]
      end
    end

  end
end
