class AllowHospitalRouteMenu < ActiveRecord::Migration[8.1]
  ORIGINAL_TYPES = "link_type IN ('none', 'page', 'tab', 'webview', 'miniprogram', 'contact')"

  def change
    remove_check_constraint :links, ORIGINAL_TYPES, name: "links_type_valid"
    add_check_constraint :links, "#{ORIGINAL_TYPES} OR (link_type = 'hospital_route' AND position = 'profile_menu')", name: "links_type_valid"
  end
end
