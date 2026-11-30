require "test_helper"
require Rails.root.join("db/migrate/20261130120000_capture_booked_departments")

class BookedDepartmentUpgradeTest < ActiveSupport::TestCase
  test "the upgrade follows established ID paths and leaves older unverified bookings intact" do
    db = ApplicationRecord.connection
    db.transaction(requires_new: true) do
      namespace = "booking_upgrade_#{SecureRandom.hex(5)}"
      db.execute("CREATE SCHEMA #{namespace}")
      db.execute("SET LOCAL search_path TO #{namespace}, public")
      db.execute("CREATE TABLE departments (id bigint PRIMARY KEY, parent_id bigint, name text, updated_at timestamp)")
      db.execute("CREATE TABLE appointments (id bigint PRIMARY KEY, department_id bigint, department_name text, created_at timestamp)")
      db.execute(<<~SQL)
        INSERT INTO departments VALUES
          (1, NULL, '甲科', '2026-01-01'), (2, NULL, '乙科', '2026-01-01'),
          (3, 1, '鼻炎', '2026-01-01'), (4, 2, '鼻炎', '2026-02-01')
      SQL
      db.execute(<<~SQL)
        INSERT INTO appointments VALUES
          (1, 3, '鼻炎', '2026-01-15'), (2, 4, '鼻炎', '2026-01-15'),
          (3, 4, '鼻炎', '2026-02-02'), (4, 1, '甲科 → 鼻炎', '2026-01-15')
      SQL
      migration = CaptureBookedDepartments.new
      migration.suppress_messages { migration.migrate(:up) }
      assert_equal [ [ 1, "甲科", "鼻炎" ], [ nil, nil, "鼻炎" ], [ 2, "乙科", "鼻炎" ], [ 1, nil, "甲科 → 鼻炎" ] ],
        db.select_rows("SELECT booked_department_id, booked_parent_name, department_name FROM appointments ORDER BY id")
      raise ActiveRecord::Rollback
    end
  end
end
