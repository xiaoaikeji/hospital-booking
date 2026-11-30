class ExpandDepartmentSnapshot < ActiveRecord::Migration[8.1]
  def up
    change_column :appointments, :department_name, :string, limit: 203, null: false
  end

  def down
    change_column :appointments, :department_name, :string, limit: 200, null: false
  end
end
