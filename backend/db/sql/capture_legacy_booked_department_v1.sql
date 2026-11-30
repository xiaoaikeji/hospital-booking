CREATE OR REPLACE FUNCTION capture_legacy_booked_department() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
  entry_id bigint := NEW.department_id;
  next_parent bigint;
  entry_name text;
  entry_changed_at timestamptz;
  path_known_since timestamptz;
  visited bigint[] := '{}';
BEGIN
  WHILE entry_id IS NOT NULL AND NOT (entry_id = ANY(visited)) LOOP
    SELECT parent_id, name, updated_at INTO next_parent, entry_name, entry_changed_at
      FROM departments WHERE id = entry_id FOR SHARE;
    EXIT WHEN NOT FOUND;
    path_known_since := GREATEST(path_known_since, entry_changed_at);
    IF next_parent IS NULL THEN
      -- Old workers create live bookings inside this transaction; paid bookings
      -- round created_at to seconds. A restored older row needs historical proof.
      IF path_known_since <= NEW.created_at OR
         NEW.created_at BETWEEN date_trunc('second', transaction_timestamp()) AND statement_timestamp() THEN
        NEW.booked_department_id := entry_id;
        NEW.booked_parent_name := CASE WHEN entry_id <> NEW.department_id THEN entry_name END;
      END IF;
      EXIT;
    END IF;
    visited := array_append(visited, entry_id);
    entry_id := next_parent;
  END LOOP;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS capture_legacy_booked_department ON appointments;
CREATE TRIGGER capture_legacy_booked_department BEFORE INSERT ON appointments
  FOR EACH ROW WHEN (NEW.booked_department_id IS NULL)
  EXECUTE FUNCTION capture_legacy_booked_department();
