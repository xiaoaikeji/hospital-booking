module Admins
  module ExportSelection
    INVALID = "请重新勾选当前筛选范围内的记录"

    private

    def export_selection(scope)
      mode = params[:export_scope]
      return scope if mode.nil? || mode == "all"

      submitted = params[:selected_ids]
      return unless mode == "selected" && submitted.is_a?(Array) && submitted.any?
      return unless submitted.all? { |id| id.is_a?(String) && /\A[1-9]\d{0,18}\z/.match?(id) && id.to_i < 2**63 }

      ids = submitted.map(&:to_i).uniq
      records = scope.where(id: ids).to_a
      records if records.size == ids.size
    end
  end
end
