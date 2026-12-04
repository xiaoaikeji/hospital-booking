class RestrictWechatPayProfileFields < ActiveRecord::Migration[8.1]
  def change
    add_check_constraint :settings, <<~SQL.squish, name: "wechat_pay_profile_metadata_only"
      NOT starts_with(key, 'wechat_pay_profile:') OR (
        settings ?& ARRAY['merchant_id', 'version', 'notify_origin'] AND
        settings - ARRAY['merchant_id', 'version', 'notify_origin'] = '{}'::jsonb
      )
    SQL
  end
end
