module Api
  module MiniProgram
    class DoctorsController < BaseController
      include BookingDirectory
      include Pagy::Method

      skip_before_action :require_session

      def index
        doctors = booking_doctor_scope
        query = params[:q].strip.presence if params[:q].is_a?(String)
        doctors = doctors.named_like(query) if query

        if (department_id = params[:department_id]).present?
          category = visible_categories[department_id]
          ids = visible_categories.values.select { |entry| entry.parent_id == category.id || entry.id == category.id }.map(&:id) if category
          doctors = category ? doctors.in_department(ids) : doctors.none
        end

        pagination, rows = pagy(:offset, doctors.by_fee(params[:sort]).ordered, limit: 20)
        render json: { doctors: serialize_booking_doctors(rows), next_page: pagination.next }
      end
    end
  end
end
