class DoctorDepartment < ApplicationRecord
  belongs_to :doctor
  belongs_to :department

  validate :belongs_to_root_department, if: :department_id_changed?

  private

  def belongs_to_root_department
    return unless department_id
    return if Department.where(id: department_id, parent_id: nil).lock("FOR SHARE").pick(:id)

    errors.add(:department, "请选择一级科室")
  end
end
