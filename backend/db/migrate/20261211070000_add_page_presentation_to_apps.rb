class AddPagePresentationToApps < ActiveRecord::Migration[8.1]
  def change
    add_column :apps, :page_presentation, :jsonb, default: {}, null: false
  end
end
