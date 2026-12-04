class AddSessionVersionToAdmins < ActiveRecord::Migration[8.1]
  def change
    add_column :admins, :session_version, :integer, null: false, default: 0
  end
end
