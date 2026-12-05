module Api
  module BookingDirectory
    private

    def booking_departments = @booking_departments ||= Department.booking_rows
    def visible_categories = @visible_categories ||= booking_departments.map(&:first).index_by { |entry| entry.id.to_s }
    def booking_doctor_scope = Doctor.current.enabled.includes(:doctor_departments).with_attached_image

    def serialize_booking_doctors(doctors)
      children = visible_categories.values.group_by(&:parent_id)
      doctors.map do |doctor|
        departments = doctor.doctor_departments.filter_map { |link| visible_categories[link.department_id.to_s] }
        department_ids = departments.map { |department| department.id.to_s }
        disease_ids = departments.flat_map { |department| children.fetch(department.id, []).map { |child| child.id.to_s } }
        doctor.slice(:name, :main_title, :good_in, :introduction, :display_on_homepage).merge(
          id: doctor.id.to_s, fee: doctor.fee_in_yuan, department_ids: department_ids, disease_ids: disease_ids, image_url: directory_image_url("doctors", doctor)
        )
      end
    end

    def directory_image_url(collection, entry)
      api_app_directory_image_url(@app.provider, @app.appid, collection, entry.id, entry.image.blob.key) if entry.image.attached?
    end
  end
end
