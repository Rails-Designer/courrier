require "test_helper"

module Courrier::Email::Providers
  class UserlistTest < Minitest::Test
    def setup
      @email = TestEmail.new(from: "devs@railsdesigner.com", to: "to@railsdesigner.com")
    end

    def test_sends_no_theme_by_default
      body = Userlist.new(api_key: "k", options: @email.options, provider_options: Courrier::Configuration::ProviderConfig.new).body

      assert_nil body.fetch("theme")
    end

    def test_sends_the_configured_theme
      config = Courrier::Configuration::ProviderConfig.new
      config.theme = "custom"

      body = Userlist.new(api_key: "k", options: @email.options, provider_options: config).body

      assert_equal "custom", body["theme"]
      refute_includes body.keys, :theme
    end
  end
end
