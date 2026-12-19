# app/api живёт в пространстве имён API: app/api/v1/base.rb => API::V1::Base
module API; end

Rails.autoloaders.main.push_dir(Rails.root.join("app/api"), namespace: API)
