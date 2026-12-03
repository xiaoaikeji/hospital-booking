module Admins::OfficialAccountMenusHelper
  MENU_FIELD_LABELS = {
    "name" => "名称", "type" => "动作类型", "url" => "跳转地址", "appid" => "小程序 AppID",
    "pagepath" => "小程序页面", "key" => "回复标识", "media_id" => "素材 ID",
    "article_id" => "文章 ID", "value" => "内容", "legacy" => "微信原有动作"
  }.freeze

  def menu_differences(submitted, observed, parent = [])
    changes = []
    [ submitted.size, observed.size ].max.times do |index|
      before = submitted[index]
      after = observed[index]
      next if before == after

      path = parent + [index + 1]
      position = path.join(" / ")
      if before.nil? || after.nil?
        changes << [position, "菜单项", before&.fetch("name"), after&.fetch("name")]
        next
      end

      ((before.keys | after.keys) - ["sub_button"]).each do |key|
        next if before[key] == after[key]
        changes << [position, MENU_FIELD_LABELS.fetch(key, key), before[key], after[key]]
      end
      changes.concat(menu_differences(before.fetch("sub_button", []), after.fetch("sub_button", []), path))
    end
    changes
  end
end
