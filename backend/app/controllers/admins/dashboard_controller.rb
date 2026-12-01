module Admins
  class DashboardController < BaseController
    PERIODS = { "week" => "本周", "last7" => "近7天", "month" => "近1个月", "year" => "近1年" }.freeze

    def index
      @today = Date.current
      @date = parse_date(params[:date]) || @today
      @records = Appointment.readable_by_admin(current_admin)
      today = @today.in_time_zone.all_day
      @waiting = @records.clinic_roster("waiting").where(appointment_date: @today).count
      @visits = @records.where(completed_at: today).count
      @success_count = @records.where(created_at: today, payment_status: "paid").count
      if current_admin.view_financial_records?
        @received = @records.wechat_receipts.where(paid_at: today).sum(:paid_amount_cents)
      end
      load_trend
      load_clinic
      load_reviews if current_admin.maintain_booking_directory?
    end

    private

    def parse_date(value)
      Date.iso8601(value) if value.is_a?(String) && value.match?(/\A\d{4}-\d\d-\d\d\z/)
    rescue Date::Error
      nil
    end

    def load_trend
      @period = params[:period].presence_in(PERIODS.keys) || "week"
      @range = case @period
      when "week" then @today.all_week(:monday)
      when "last7" then (@today - 6)..@today
      when "month" then (@today.tomorrow << 1)..@today
      when "year" then (@today.tomorrow << 12)..@today
      end
      month = parse_date(params[:month])
      if @period == "year" && month && month == month.beginning_of_month && month.end_of_month >= @range.begin && month <= @range.end
        @month = month
        @range = [ month, @range.begin ].max..[ month.end_of_month, @range.end ].min
      end
      @monthly = @period == "year" && !@month
      records = @records.effective_bookings.where(appointment_date: @range)
      group = @monthly ? Arel.sql("date_trunc('month', appointment_date)::date") : :appointment_date
      counts = records.group(group).count
      @buckets = @monthly ? @range.map(&:beginning_of_month).uniq : @range.to_a
      @values = @buckets.map { |date| counts.fetch(date, 0) }
    end

    def load_clinic
      @doctors = Doctor.current.enabled.ordered.includes(departments: :parent).to_a
      @calendar = ScheduleCalendar.new(@doctors.map(&:id), [ @date ])
      @doctor = @doctors.find { |doctor| doctor.id.to_s == params[:doctor_id] }
      @mode = params[:mode].presence_in(Appointment::ROSTER_LABELS.keys) || (@date < @today ? "effective" : "waiting")
      day = @records.where(appointment_date: @date)
      @waiting_by_doctor = day.clinic_roster("waiting").group(:doctor_id).count
      roster = day.clinic_roster(@mode)
      roster = roster.where(doctor_id: @doctor.id) if @doctor
      @roster_count = roster.count
      @roster = roster.by_daily_number.limit(4)
    end

    def load_reviews
      requested = { items: [ { kind: "cancel", status: "requested", requested_by_type: "User" } ] }
      reviews = @records.current.where("refund_data @> ?", requested.to_json)
      @review_count = reviews.count
      @reviews = reviews.order(:cancel_requested_at, :id).limit(3)
    end
  end
end
