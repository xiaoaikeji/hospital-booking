module Admins
  class BaseController < ApplicationController
    include DemoSubmissionGuard
    include Pagy::Method

    layout "admins"
    before_action :authenticate_admin!
    before_action :verify_enabled_admin
    before_action -> { response.headers["Cache-Control"] = "no-store" }
    before_action :refresh_storage_configuration
    rescue_from BookingDemo::SubmissionBlocked, with: :reject_demo_submission
    rescue_from IntegrationSettings::ConfigurationError do
      render file: Rails.public_path.join("503.html"), layout: false, status: :service_unavailable
    end

    helper_method :list_page_params

    private

    def demo_read_action?
      case controller_path
      when "admins/wechat_qrcodes" then action_name == "refresh"
      when "admins/hospital_notices" then action_name == "preview"
      when "admins/doctors" then action_name == "export_schedule"
      when "admins/reservations" then action_name == "export"
      when "admins/poster_codes" then action_name == "create"
      end
    end

    def reject_demo_submission
      if request.format.html? && !request.xhr?
        redirect_back_or_to admins_root_path, allow_other_host: false, alert: BookingDemo::MESSAGE, status: :see_other
      else
        render json: { error: BookingDemo::MESSAGE, code: "demo_submission_blocked" }, status: :unprocessable_content
      end
    end

    def list_page_params
      page = params[:page]
      page.is_a?(String) && page.match?(/\A[1-9]\d{0,8}\z/) ? { page: page } : {}
    end

    # Tabler 的范围框使用短划线分隔起止日，单独选择一天时只提交一个日期。
    def list_date_range(value)
      return Range.new(nil, nil) if value.blank?

      parts = value.to_s.split("–", 3).map(&:strip)
      raise ActionController::BadRequest, "日期范围无效" if parts.size > 2 || parts.all?(&:blank?)

      days = parts.map do |part|
        next if part.empty?
        raise ActionController::BadRequest, "日期格式无效" unless /\A\d{4}-\d{2}-\d{2}\z/.match?(part)

        Date.iso8601(part)
      end
      days.first..days.last
    rescue Date::Error
      raise ActionController::BadRequest, "日期格式无效"
    end

    def verify_enabled_admin
      return if current_admin.enabled?
      sign_out(:admin)
      redirect_to new_admin_session_path, alert: "账号已停用", status: :see_other
    end

    def require_super_admin!
      render file: Rails.public_path.join("403.html"), layout: false, status: :forbidden unless current_admin.super_admin?
    end

    def require_directory_editor!
      render file: Rails.public_path.join("403.html"), layout: false, status: :forbidden unless current_admin.maintain_booking_directory?
    end

    def refresh_storage_configuration
      StorageConfiguration.refresh!
    end
  end
end
