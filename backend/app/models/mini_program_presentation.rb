class MiniProgramPresentation
  include ActiveModel::Model

  APPEARANCES = %w[A B].freeze
  TAB_PATHS = {
    "home" => "/pages/index/index", "booking" => "/pages/booking/index", "profile" => "/pages/ucenter/index"
  }.freeze
  MAX_LABEL = 12
  attr_accessor :appearance, :tabs

  def self.for(app)
    return new(app.page_presentation) if app.page_presentation.present?

    defaults = TAB_PATHS.each_with_index.to_h do |(key, path), index|
      [key, { "label" => Link::TAB_DESTINATIONS.fetch(path), "enabled" => true, "sort_order" => index * 10 }]
    end
    new(appearance: "A", tabs: defaults)
  end

  validate do
    errors.add(:base, "请选择有效的外观") unless APPEARANCES.include?(appearance)
    unless tabs.is_a?(Hash) && tabs.keys.sort == TAB_PATHS.keys.sort
      errors.add(:base, "请填写完整的底部导航")
      next
    end
    TAB_PATHS.each do |key, path|
      row = tabs[key]
      unless row.is_a?(Hash) && [true, false, "1", "0"].include?(row["enabled"]) &&
          row["label"].is_a?(String) && row["label"].strip.length.in?(1..MAX_LABEL) &&
          row["sort_order"].to_s.match?(/\A\d{1,3}\z/)
        errors.add(:base, "#{Link::TAB_DESTINATIONS.fetch(path)}的名称须为 1 至 #{MAX_LABEL} 个字符，排序须为 0 至 999 的整数")
      end
    end
    errors.add(:base, "请至少显示一个底部导航入口") if errors.empty? && TAB_PATHS.keys.none? { |key| enabled?(key) }
  end

  def enabled?(key) = [true, "1"].include?(tabs&.dig(key, "enabled"))

  def settings
    rows = tabs.to_h do |key, row|
      [key, { "label" => row.fetch("label").strip, "sort_order" => row.fetch("sort_order").to_i, "enabled" => enabled?(key) }]
    end
    { "appearance" => appearance, "tabs" => rows }
  end

  def public_values
    visible = TAB_PATHS.keys.select { |key| enabled?(key) }
    ordered = visible.sort_by { |key| [tabs.fetch(key).fetch("sort_order"), TAB_PATHS.keys.index(key)] }
    tab_bar = ordered.map do |key|
      { label: tabs.fetch(key).fetch("label"), url: TAB_PATHS.fetch(key), link_type: "tab", icon: key }
    end
    { appearance: appearance, tab_bar: tab_bar }
  end
end
