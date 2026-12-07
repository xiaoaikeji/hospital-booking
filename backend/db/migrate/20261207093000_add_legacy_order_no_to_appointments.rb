class AddLegacyOrderNoToAppointments < ActiveRecord::Migration[8.1]
  def change
    add_column :appointments, :legacy_order_no, :string, limit: 20
    add_index :appointments, :legacy_order_no, unique: true, where: "legacy_order_no IS NOT NULL"
  end
end
