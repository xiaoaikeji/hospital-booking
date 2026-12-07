class Doctor < DirectoryEntry
  ENABLED_LIMIT = 5
  ENABLED_LOCK_ID = 71_020_022
  FEE_SORT_DIRECTIONS = { "fee_asc" => :asc, "fee_desc" => :desc }.freeze

  has_many :doctor_departments
  has_many :departments, through: :doctor_departments
  has_many :schedules
  scope :current, -> { where(deleted_at: nil) }
  scope :for_appointment_filter, ->(appointments) { current.or(where(id: appointments.select(:doctor_id))) }
  scope :named_like, ->(query) { where("doctors.name ILIKE ?", "%#{sanitize_sql_like(query)}%") }
  scope :in_department, ->(id) { where(id: DoctorDepartment.where(department_id: id).select(:doctor_id)) }
  scope :by_fee, ->(sort) do
    direction = FEE_SORT_DIRECTIONS[sort]
    order(fee: direction) if direction
  end
  normalizes :main_title, :description, :good_in, :introduction, with: ->(value) { value.strip.presence }

  validates :main_title, length: { maximum: 100, too_long: "最多 100 个字符" }
  validates :fee, numericality: { greater_than_or_equal_to: 0, less_than: 100_000_000, message: "请输入有效的挂号费" }
  validate :fee_precision
  validate :within_enabled_limit, if: -> { enabled? && deleted_at.nil? && (new_record? || will_save_change_to_status? || will_save_change_to_deleted_at?) }

  def edit_revision
    values = [ id, name, main_title, department_ids.sort, fee, sort_order, good_in, introduction,
      display_on_homepage, image_attachment&.blob_id ]
    Digest::SHA256.hexdigest(values.to_json)
  end

  def fee_in_yuan
    fee.to_s("F").sub(/\.?0+\z/, "")
  end

  def department_names
    departments.sort_by { |entry| [ entry.sort_order, entry.id ] }.map(&:name).join("、")
  end

  private

  def fee_precision
    amount = BigDecimal(fee_before_type_cast.to_s, exception: false)
    errors.add(:fee, "挂号费最多保留两位小数") if amount&.finite? && amount != amount.round(2)
  end

  def within_enabled_limit
    # The count and write must share a transaction, including when there are no enabled rows to lock.
    self.class.connection_pool.with_connection do |connection|
      connection.execute("SELECT pg_advisory_xact_lock(#{ENABLED_LOCK_ID})")
    end
    if self.class.current.enabled.where.not(id: id).count >= ENABLED_LIMIT
      errors.add(:status, "开源版最多同时启用 #{ENABLED_LIMIT} 位医生，请先停用一位医生")
    end
  end
end
