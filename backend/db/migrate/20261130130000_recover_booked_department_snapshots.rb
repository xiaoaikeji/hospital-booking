class RecoverBookedDepartmentSnapshots < ActiveRecord::Migration[8.1]
  def up
    # An upgrading database can still receive bookings from the previous release.
    # Install the insert guard before scanning so no booking falls between the two.
    execute Rails.root.join("db/sql/capture_legacy_booked_department_v1.sql").read

    # Earlier writers either stored an individual directory name, or a selected
    # root ID and a full booking path. A root's sort timestamp does not invalidate
    # that explicit path. A bare disease name cannot establish its former parent.
    execute <<~SQL
      WITH RECURSIVE directory(id, root_id, root_name, known_since) AS (
        SELECT id, id, name, updated_at FROM departments WHERE parent_id IS NULL
        UNION ALL
        SELECT child.id, parent.root_id, parent.root_name, GREATEST(child.updated_at, parent.known_since)
        FROM departments child JOIN directory parent ON parent.id = child.parent_id
      )
      UPDATE appointments a SET booked_department_id = d.root_id,
        booked_parent_name = CASE WHEN d.id <> d.root_id THEN d.root_name END
      FROM directory d
      WHERE a.booked_department_id IS NULL AND a.department_id = d.id
        AND (d.known_since <= a.created_at OR (
          d.id = d.root_id AND starts_with(a.department_name, d.root_name || ' → ')
          AND length(a.department_name) > length(d.root_name || ' → ')
        ))
    SQL
  end

  def down
    # Recovered booking snapshots are historical evidence and remain valid.
    execute "DROP TRIGGER capture_legacy_booked_department ON appointments"
    execute "DROP FUNCTION capture_legacy_booked_department()"
  end
end
