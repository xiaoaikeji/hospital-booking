require "test_helper"
require Rails.root.join("db/migrate/20261130120000_capture_booked_departments")
require Rails.root.join("db/migrate/20261130130000_recover_booked_department_snapshots")

class BookedDepartmentUpgradeTest < ActiveSupport::TestCase
  test "the upgrade follows established ID paths and leaves older unverified bookings intact" do
    with_old_database do |db|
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
    end
  end

  test "a hospital upgrading in place recovers its roster and captures old writers until cutover" do
    with_old_database do |db|
      db.execute(<<~SQL)
        INSERT INTO departments VALUES
          (1, NULL, '甲科', '2026-01-20'), (2, NULL, '乙科', '2026-01-01'),
          (3, 1, '鼻炎', '2026-01-01'), (4, 2, '鼻炎', '2026-01-20');
        INSERT INTO appointments VALUES
          (1, 1, '甲科 → 鼻炎', '2026-01-10'), (2, 4, '鼻炎', '2026-01-10');
      SQL
      initial = CaptureBookedDepartments.new
      initial.suppress_messages { initial.migrate(:up) }
      assert_nil db.select_value("SELECT booked_department_id FROM appointments WHERE id = 1")
      db.execute("INSERT INTO appointments (id, department_id, department_name, created_at) VALUES (3, 2, '乙科', '2026-02-01')")

      repair = RecoverBookedDepartmentSnapshots.new
      repair.suppress_messages { repair.migrate(:up) }
      assert_equal [[1, nil], [nil, nil], [2, nil]], departments_for_orders(db)

      db.execute(<<~SQL)
        INSERT INTO appointments (id, department_id, department_name, created_at) VALUES
          (4, 1, '甲科 → 鼻炎', '2026-02-02'), (5, 3, '鼻炎', '2026-02-02');
        UPDATE departments SET parent_id = 2, updated_at = '2026-02-03' WHERE id = 3;
        UPDATE departments SET name = '新甲科', updated_at = '2026-02-03' WHERE id = 1;
        INSERT INTO appointments (id, department_id, department_name, created_at) VALUES
          (6, 3, '鼻炎', '2026-02-04'), (7, 4, '鼻炎', '2026-01-10');
      SQL
      expected = [[1, nil], [nil, nil], [2, nil], [1, nil], [1, "甲科"], [2, "乙科"], [nil, nil]]
      assert_equal expected, departments_for_orders(db)
      repair.suppress_messages do
        repair.migrate(:down)
        repair.migrate(:up)
      end
      assert_equal expected, departments_for_orders(db)
    end
  end

  private

  def departments_for_orders(db)
    db.select_rows("SELECT booked_department_id, booked_parent_name FROM appointments ORDER BY id")
  end

  def with_old_database
    db = ApplicationRecord.connection
    db.transaction(requires_new: true) do
      namespace = "booking_upgrade_#{SecureRandom.hex(5)}"
      db.execute("CREATE SCHEMA #{namespace}")
      db.execute("SET LOCAL search_path TO #{namespace}, public")
      db.execute("CREATE TABLE departments (id bigint PRIMARY KEY, parent_id bigint, name text, updated_at timestamp)")
      db.execute("CREATE TABLE appointments (id bigint PRIMARY KEY, department_id bigint, department_name text, created_at timestamp)")
      yield db
      raise ActiveRecord::Rollback
    end
  end
end
