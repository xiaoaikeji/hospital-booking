class AddSharedHospitalRouteMenu < ActiveRecord::Migration[8.1]
  def up
    # Fresh installs get the complete default menu during seeding.
    execute <<~SQL
      INSERT INTO links (position, name, link_type, sort_order, created_at, updated_at)
      SELECT 'profile_menu', '来院路线', 'hospital_route', 50, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      WHERE EXISTS (SELECT 1 FROM settings WHERE key = 'page_links_defaults')
        AND NOT EXISTS (SELECT 1 FROM links WHERE app_id IS NULL AND position = 'profile_menu' AND link_type = 'hospital_route')
    SQL
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "The hospital may have customized its hospital route menu"
  end
end
