ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Each parallel database can generate the same blob key for identical input.
    parallelize_setup do |worker|
      ActiveStorage::Blob.services
      configs = Rails.application.config.active_storage.service_configurations
      configs.fetch("test")["root"] = Rails.root.join("tmp", "storage-#{worker}")
      registry = ActiveStorage::Service::Registry.new(configs)
      ActiveStorage::Blob.services = registry
      ActiveStorage::Blob.service = registry.fetch(:test)
    end

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Add more helper methods to be used by all tests here...
  end
end
