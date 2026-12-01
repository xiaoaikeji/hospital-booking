module Admins::DashboardHelper
  def dashboard_path(**changes)
    state = { period: @period, month: @month, date: @date, doctor_id: @doctor&.id, mode: @mode }
    admins_root_path(state.merge(changes).compact)
  end

  def clinic_date_path(day = nil)
    dashboard_path(date: day, mode: nil)
  end

  def bucket_path(day)
    @monthly ? dashboard_path(month: day) : clinic_date_path(day)
  end

  def roster_filters
    { date_range: @date.iso8601, status: @mode, doctor_id: @doctor&.id }.compact
  end
end
