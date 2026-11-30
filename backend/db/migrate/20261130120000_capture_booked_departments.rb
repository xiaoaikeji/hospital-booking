class CaptureBookedDepartments < ActiveRecord::Migration[8.1]
  def up
    add_reference :appointments, :booked_department, foreign_key: { to_table: :departments }
    add_column :appointments, :booked_parent_name, :string, limit: 100

    # The previous writer saved the selected directory ID, even for a child.
    # Walk by ID. The audit recorded which fields changed, but not their old values.
    execute <<~SQL
      WITH RECURSIVE edits AS (
        SELECT target_id, MAX(created_at) AS last_edit,
               MAX(created_at) FILTER (WHERE details->'fields' ? 'parent_id') AS last_move
        FROM logs
        WHERE target_type = 'Department' AND status = 'success'
          AND action IN ('department.update', 'department.enable', 'department.disable', 'department.reorder')
        GROUP BY target_id
      ), entries AS (
        SELECT d.*, CASE WHEN edits.last_edit >= d.updated_at
                         THEN COALESCE(edits.last_move, d.created_at)
                         ELSE d.updated_at END AS known_since
        FROM departments d LEFT JOIN edits ON edits.target_id = d.id
      ), directory(id, root_id, root_name, known_since) AS (
        SELECT id, id, name, known_since FROM entries WHERE parent_id IS NULL
        UNION ALL
        SELECT child.id, parent.root_id, parent.root_name, GREATEST(child.known_since, parent.known_since)
        FROM entries child JOIN directory parent ON parent.id = child.parent_id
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
