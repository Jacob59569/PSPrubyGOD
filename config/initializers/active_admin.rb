ActiveAdmin.setup do |config|
  config.site_title = "Payment Platform"
  config.authentication_method = :authenticate_admin!
  config.current_user_method = false
  config.logout_link_path = false
  config.comments = false
  config.batch_actions = false
  config.localize_format = :long
end
