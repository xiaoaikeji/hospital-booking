class RemoveKeysFromWechatPayProfiles < ActiveRecord::Migration[8.1]
  def up
    # An older active settings row can contain admin overrides for both versions.
    active = WechatPaySettings.new
    if (row = Setting.lock.find_by(key: "wechat_pay")) && active.value("merchant_id").present?
      (WechatPaySettings::VERSIONS.keys - [active.value("version")]).each do |version|
        fields = WechatPaySettings::MATERIAL.fetch(version) + [version == "v2" ? "v2_tls_disabled" : "backup_disabled"]
        overrides = row.settings.slice(*fields)
        next if overrides.empty?

        account = Setting.find_or_initialize_by(key: WechatPaySettings.account_key(version, active.value("merchant_id")))
        account.update!(settings: overrides.merge(account.settings))
        row.update!(settings: row.settings.except(*fields))
      end
    end
    # Keep callback references intact. The old archive did not record the source
    # of a secret, so never promote its contents to an admin-managed credential.
    Setting.where("starts_with(key, ?)", "wechat_pay_profile:").find_each do |row|
      next unless row.settings.key?("material")

      material = ActiveRecord::Encryption.encryptor.decrypt(row.settings.fetch("material").fetch("ciphertext"))
      original = JSON.parse(material)
      profile = original.slice(*WechatPaySettings::COMMON)
      begin
        current = WechatPaySettings.for_order!(profile)
        if original["version"] == "v2" && WechatPaySettings::V2_TLS.all? { |field| original[field].present? }
          WechatPaySettings.refund_tls!(current)
        end
      rescue WechatPaySettings::Invalid
        raise ActiveRecord::MigrationError, "请先为原商户 #{profile.fetch('merchant_id')} 配置 #{profile.fetch('version')} 的有效凭据，再迁移支付快照"
      end
      row.update!(settings: profile)
    end
    Setting.where("starts_with(key, ?)", "wechat_pay_current:").delete_all
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "历史支付密钥不能从订单元数据重建"
  end
end
