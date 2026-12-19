require "spec_helper"
ENV["RAILS_ENV"] = "test"
require_relative "../config/environment"
require "rspec/rails"
require "webmock/rspec"

Dir[Rails.root.join("spec/support/**/*.rb")].each { |file| require file }
ActiveRecord::Migration.maintain_test_schema!

RSpec.configure do |config|
  config.use_transactional_fixtures = true
  config.include FactoryBot::Syntax::Methods
  config.include ActiveJob::TestHelper
  config.include ActiveSupport::Testing::TimeHelpers
  config.include PspHelpers
  config.include RSpec::Rails::RequestExampleGroup, file_path: %r{spec/(api|admin)}
end
