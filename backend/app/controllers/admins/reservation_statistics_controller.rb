module Admins
  class ReservationStatisticsController < BaseController
    PERIODS = { "day" => ["近1天", 1.day], "week" => ["近1周", 1.week], "month" => ["近1个月", 1.month],
      "quarter" => ["近3个月", 3.months], "half_year" => ["近6个月", 6.months], "year" => ["近1年", 1.year] }.freeze
    UNITS = { "hour" => "小时", "day" => "日", "week" => "周", "month" => "月", "year" => "年" }.freeze

    def index
      @period = params[:period].presence_in(PERIODS.keys) || "week"
      @unit = params[:unit].presence_in(UNITS.keys) || "day"
      tomorrow = Date.current.tomorrow
      days = (tomorrow - PERIODS.fetch(@period).last).to_date.in_time_zone...tomorrow.in_time_zone
      records = Appointment.readable_by_admin(current_admin).where(payment_status: "paid")
      @finance = current_admin.view_financial_records?
      if @finance
        merchants = records.distinct.order(:mch_id).pluck(:mch_id).compact_blank
        selected = params.permit(:exclude_merchant)[:exclude_merchant].presence
        @merchant_options = (merchants | Array(selected)).index_with(&:itself)
      end
      @doctors = Doctor.for_appointment_filter(records).order(:name, :id).pluck(:name, :id)
      @apps = App.where(app_type: "mini_program").order(:id).map { |app| [app.display_name, "#{app.provider}/#{app.appid}"] }
      records = records.where(doctor_id: params[:doctor_id]) if params[:doctor_id].present?
      if params[:app].is_a?(String) && params[:app].present?
        platform, appid = params[:app].split("/", 2)
        records = records.where(source_platform: platform, source_appid: appid)
      end
      if params[:channel].is_a?(String) && params[:channel].present?
        records = records.joins(<<~SQL.squish).where("user_apps.first_entry ->> 'channel_scene' = ?", params[:channel])
          JOIN user_apps ON user_apps.user_id = appointments.user_id AND user_apps.provider = appointments.source_platform
            AND user_apps.appid = appointments.source_appid
        SQL
      end
      if @finance && params[:exclude_merchant].is_a?(String) && params[:exclude_merchant].present?
        records = records.where("appointments.mch_id IS DISTINCT FROM ?", params[:exclude_merchant])
      end

      measures = [Arel.sql("count(*)"), Arel.sql("count(*) FILTER (WHERE appointments.status <> 'cancelled')")]
      measures << Arel.sql("sum(appointments.paid_amount_cents)") if @finance
      zone = Appointment.connection.quote(Time.zone.tzinfo.name)
      group_time = ->(column) { Arel.sql("date_trunc('#{@unit}', appointments.#{column} AT TIME ZONE #{zone})") }
      Appointment.transaction(isolation: :repeatable_read) do
        created = group_time.call("created_at")
        bookings = records.where(created_at: days).group(created).pluck(created, *measures)
        visits = records.where(completed_at: days).group(group_time.call("completed_at")).count
        @rows = bookings.to_h { |bucket, successful, effective, cash| [bucket, [successful, effective, cash, 0]] }
        visits.each { |bucket, count| (@rows[bucket] ||= [0, 0, 0, 0])[3] = count }
        @rows = @rows.sort.reverse
      end
    end
  end
end
