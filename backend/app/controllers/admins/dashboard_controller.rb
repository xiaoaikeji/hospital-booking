module Admins
  class DashboardController < BaseController
    def index
      today = Time.current.all_day
      @success_count = Appointment.where(created_at: today, payment_status: "paid").count
      @visits = Appointment.where(completed_at: today).count
      @effective = Appointment.where(created_at: today, payment_status: "paid").where.not(status: "cancelled").count
      @received = Appointment.wechat_receipts.where(paid_at: today).sum(:paid_amount_cents) if current_admin.view_financial_records?
    end
  end
end
