require "test_helper"

class BookingDemoSettingsTest < ActiveSupport::TestCase
  test "deployment setting overrides credentials and absence defaults to normal operation" do
    credentials = Rails.application.credentials
    had_setting = credentials.keys.include?(:booking_demo_mode)
    original_setting = credentials[:booking_demo_mode]
    original_env = ENV.delete("BOOKING_DEMO_MODE")

    credentials.delete(:booking_demo_mode)
    refute BookingDemo.enabled?
    credentials[:booking_demo_mode] = true
    assert BookingDemo.enabled?
    ENV["BOOKING_DEMO_MODE"] = "0"
    refute BookingDemo.enabled?
    credentials[:booking_demo_mode] = false
    ENV["BOOKING_DEMO_MODE"] = "1"
    assert BookingDemo.enabled?
  ensure
    ENV["BOOKING_DEMO_MODE"] = original_env
    if had_setting
      credentials[:booking_demo_mode] = original_setting
    else
      credentials.delete(:booking_demo_mode)
    end
  end
end
