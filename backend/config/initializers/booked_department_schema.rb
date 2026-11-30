# Rails' Ruby schema dumps tables and foreign keys but omits PostgreSQL triggers.
module BookedDepartmentSchemaDump
  private

  def trailer(stream)
    installed = @connection.select_value(<<~SQL)
      SELECT EXISTS (SELECT 1 FROM pg_trigger WHERE tgrelid = to_regclass('appointments')
        AND tgname = 'capture_legacy_booked_department' AND NOT tgisinternal)
    SQL
    if installed
      stream.puts
      stream.puts '  execute Rails.root.join("db/sql/capture_legacy_booked_department_v1.sql").read'
    end
    super
  end
end

ActiveSupport.on_load(:active_record_postgresqladapter) do
  ActiveRecord::ConnectionAdapters::PostgreSQL::SchemaDumper.prepend(BookedDepartmentSchemaDump)
end
