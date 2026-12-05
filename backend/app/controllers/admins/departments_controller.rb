module Admins
  class DepartmentsController < DirectoryEntriesController
    ENTRY_MODEL = Department
    ENTRY_TITLE = "科室管理"
    ENTRY_LABEL = "科室"

    private

    def list_scope(filters) = super.includes(:parent)
    def permitted_fields = super + [ :parent_id ]

    def entry_label = (@entry&.parent_id ? "病种" : "科室")

    def entry_details
      { "上级科室" => @entry.parent&.name }
    end

    def form_options
      @parent_options = Department.where(parent_id: nil).where.not(id: @entry.id).ordered.pluck(:name, :id)
      @parent_options.clear if @entry.persisted? && (@entry.children.exists? || @entry.doctor_departments.exists?)
    end
  end
end
