class BindDoctorsToRootDepartments < ActiveRecord::Migration[8.1]
  def up
    execute "LOCK TABLE departments IN SHARE MODE"
    execute "LOCK TABLE doctor_departments IN SHARE ROW EXCLUSIVE MODE"
    execute <<~SQL
      INSERT INTO doctor_departments (doctor_id, department_id, created_at, updated_at)
      SELECT links.doctor_id, diseases.parent_id, MIN(links.created_at), MAX(links.updated_at)
      FROM doctor_departments links
      JOIN departments diseases ON diseases.id = links.department_id
      WHERE diseases.parent_id IS NOT NULL
      GROUP BY links.doctor_id, diseases.parent_id
      ON CONFLICT (doctor_id, department_id) DO NOTHING
    SQL
    execute <<~SQL
      DELETE FROM doctor_departments links
      USING departments diseases
      WHERE links.department_id = diseases.id AND diseases.parent_id IS NOT NULL
    SQL
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Individual disease assignments were consolidated into their departments"
  end
end
