require "test_helper"

module Courrier::Email::Providers
  class SmtpcomTest < Minitest::Test
    def setup
      email = TestEmail.new(
        from: "devs@railsdesigner.com",
        to: "first@example.com, second@example.com",
        reply_to: "support@railsdesigner.com",
        cc: "copy@example.com",
        bcc: "archive@example.com"
      )

      @provider = provider_for(email)
    end

    def test_formats_transactional_email
      assert_equal(
        {
          "channel" => "test_channel",
          "recipients" => {
            "to" => [{"address" => "first@example.com"}, {"address" => "second@example.com"}],
            "cc" => [{"address" => "copy@example.com"}],
            "bcc" => [{"address" => "archive@example.com"}]
          },
          "originator" => {
            "from" => {"address" => "devs@railsdesigner.com"},
            "reply_to" => {"address" => "support@railsdesigner.com"}
          },
          "subject" => "Test Subject",
          "body" => {
            "parts" => [
              {"type" => "text/plain", "charset" => "UTF-8", "encoding" => "base64", "content" => ["Test Body"].pack("m0")},
              {"type" => "text/html", "charset" => "UTF-8", "encoding" => "base64", "content" => ["<p>Test HTML Body</p>"].pack("m0")}
            ]
          }
        },
        @provider.body
      )
    end

    def test_omits_optional_addresses_when_not_set
      body = provider_for(TestEmail.new(from: "devs@railsdesigner.com", to: "first@example.com")).body

      refute_includes body["recipients"].keys, "cc"
      refute_includes body["recipients"].keys, "bcc"
      refute_includes body["originator"].keys, "reply_to"
    end

    def test_omits_empty_body_parts
      html_only = Courrier::Email::Options.new(from: "devs@railsdesigner.com", to: "first@example.com", html: "<p>Hi</p>")
      text_only = Courrier::Email::Options.new(from: "devs@railsdesigner.com", to: "first@example.com", text: "Hi")

      assert_equal ["text/html"], provider_for_options(html_only).body.dig("body", "parts").map { it["type"] }
      assert_equal ["text/plain"], provider_for_options(text_only).body.dig("body", "parts").map { it["type"] }
    end

    def test_requires_a_channel
      provider = Smtpcom.new(
        api_key: "test_key",
        options: TestEmail.new(from: "devs@railsdesigner.com", to: "first@example.com").options,
        provider_options: Courrier::Configuration::ProviderConfig.new
      )

      error = assert_raises(Courrier::ArgumentError) { provider.body }

      assert_match(/channel/, error.message)
    end

    def test_authenticates_with_api_key
      assert_equal(
        {"Authorization" => "Basic #{["api:test_key"].pack("m0")}"},
        @provider.send(:default_headers)
      )
    end

    def test_is_available_through_provider_registry
      mock_provider = Minitest::Mock.new
      mock_provider.expect(:deliver, nil)

      Smtpcom.stub :new, mock_provider do
        Courrier::Email::Provider.new(
          provider: "smtpcom",
          api_key: "test_key",
          options: @provider.instance_variable_get(:@options)
        ).deliver
      end

      mock_provider.verify
    end

    def test_omits_empty_address_fields
      email = TestEmail.new(
        from: "devs@railsdesigner.com",
        to: "first@example.com",
        cc: "",
        bcc: "   ",
        reply_to: ","
      )

      body = provider_for(email).body

      refute_includes body["recipients"].keys, "cc"
      refute_includes body["recipients"].keys, "bcc"
      refute_includes body["originator"].keys, "reply_to"
    end

    def test_sends_display_name_in_its_own_field
      email = TestEmail.new(
        from: "Rails Designer <devs@railsdesigner.com>",
        to: 'Jane Doe <jane@example.com>, "Doe, \\"Johnny\\" John" <john@example.com>, bare@example.com',
        reply_to: "Support <support@railsdesigner.com>"
      )

      body = provider_for(email).body

      assert_equal(
        [
          {"address" => "jane@example.com", "name" => "Jane Doe"},
          {"address" => "john@example.com", "name" => 'Doe, "Johnny" John'},
          {"address" => "bare@example.com"}
        ],
        body["recipients"]["to"]
      )
      assert_equal({"address" => "devs@railsdesigner.com", "name" => "Rails Designer"}, body["originator"]["from"])
      assert_equal({"address" => "support@railsdesigner.com", "name" => "Support"}, body["originator"]["reply_to"])
    end

    private

    def provider_for(email) = provider_for_options(email.options)

    def provider_for_options(options)
      provider_options = Courrier::Configuration::ProviderConfig.new
      provider_options.channel = "test_channel"

      Smtpcom.new(api_key: "test_key", options: options, provider_options: provider_options)
    end
  end
end
