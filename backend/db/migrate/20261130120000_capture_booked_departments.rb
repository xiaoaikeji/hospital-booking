class CaptureBookedDepartments < ActiveRecord::Migration[8.1]
  def up
    add_reference :appointments, :booked_department, foreign_key: { to_table: :departments }
    add_column :appointments, :booked_parent_name, :string, limit: 100

    # The previous writer saved the selected directory ID, even for a child.
    # A later rename log cannot rule out an earlier unaudited move. Only
    # use a path whose directory records predate the booking in their current form.
    execute <<~SQL
      WITH RECURSIVE directory(id, root_id, root_name, known_since) AS (
        SELECT id, id, name, updated_at FROM departments WHERE parent_id IS NULL
        UNION ALL
        SELECT child.id, parent.root_id, parent.root_name, GREATEST(child.updated_at, parent.known_since)
        FROM departments child JOIN directory parent ON parent.id = child.parent_id
      )
      UPDATE appointments a SET booked_department_id = directory.root_id,
        booked_parent_name = CASE WHEN directory.id <> directory.root_id THEN directory.root_name END
      FROM directory WHERE directory.id = a.department_id AND directory.known_since <= a.created_at
    SQL
  end

  def down
    remove_column :appointments, :booked_parent_name
    remove_reference :appointments, :booked_department, foreign_key: { to_table: :departments }
  end
end
