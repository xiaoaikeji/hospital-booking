class NumberSuccessfulAppointments < ActiveRecord::Migration[8.1]
  def change
    add_column :appointments, :daily_number, :integer
    add_index :appointments, %i[appointment_date daily_number], unique: true, where: "daily_number IS NOT NULL"
    reversible do |direction|
      direction.up do
        execute <<~SQL
          WITH numbered AS (
            SELECT id, row_number() OVER (
              PARTITION BY appointment_date ORDER BY COALESCE(paid_at, created_at), id
            ) AS number
            FROM appointments WHERE payment_status = 'paid' AND appointment_date >= '#{Date.current.iso8601}'
          )
          UPDATE appointments SET daily_number = numbered.number FROM numbered WHERE appointments.id = numbered.id
        SQL
      end
    end
  end
end
