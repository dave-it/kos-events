ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

# Schlüssel für Push-Tests (versendet wird nie wirklich, WebPush wird in den Tests ersetzt).
vapid = WebPush.generate_key
ENV["VAPID_PUBLIC_KEY"] ||= vapid.public_key
ENV["VAPID_PRIVATE_KEY"] ||= vapid.private_key
require_relative "test_helpers/session_test_helper"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Add more helper methods to be used by all tests here...
  end
end
