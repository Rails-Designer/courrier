require "test_helper"

module Courrier::Email::Providers
  class SesTest < Minitest::Test
    def setup
      email = TestEmail.new(
        from: "devs@railsdesigner.com",
        to: "to@railsdesigner.com, cc@railsdesigner.com",
        reply_to: "support@railsdesigner.com",
        cc: "bcc@railsdesigner.com",
        bcc: "archive@railsdesigner.com"
      )

      @provider = Ses.new(api_key: "test_key", options: email.options)
    end

    def test_formats_transactional_email
      assert_equal(
        {
          "FromEmailAddress" => "devs@railsdesigner.com",
          "Destination" => {
            "ToAddresses" => ["to@railsdesigner.com", "cc@railsdesigner.com"],
            "CcAddresses" => ["bcc@railsdesigner.com"],
            "BccAddresses" => ["archive@railsdesigner.com"]
          },
          "ReplyToAddresses" => ["support@railsdesigner.com"],
          "Content" => {
            "Simple" => {
              "Subject" => {"Data" => "Test Subject"},
              "Body" => {
                "Text" => {"Data" => "Test Body"},
                "Html" => {"Data" => "<p>Test HTML Body</p>"}
              }
            }
          }
        },
        @provider.body
      )
    end

    def test_splits_a_comma_separated_recipient_string
      email = TestEmail.new(from: "devs@railsdesigner.com", to: "a@railsdesigner.com, b@railsdesigner.com, c@railsdesigner.com")

      assert_equal ["a@railsdesigner.com", "b@railsdesigner.com", "c@railsdesigner.com"], Ses.new(api_key: "k", options: email.options).body["Destination"]["ToAddresses"]
    end

    def test_keeps_a_comma_inside_a_quoted_display_name
      recipient = Courrier::Email::Address.with_name("cc@railsdesigner.com", "Rails, Designer")
      email = TestEmail.new(from: "devs@railsdesigner.com", to: "#{recipient}, cc@railsdesigner.com")

      assert_equal [recipient, "cc@railsdesigner.com"], Ses.new(api_key: "k", options: email.options).body["Destination"]["ToAddresses"]
    end

    def test_omits_empty_address_fields
      email = TestEmail.new(from: "devs@railsdesigner.com", to: "to@railsdesigner.com", cc: "", bcc: "   ", reply_to: ",")

      body = Ses.new(api_key: "k", options: email.options).body

      refute_includes body["Destination"].keys, "CcAddresses"
      refute_includes body["Destination"].keys, "BccAddresses"
      refute_includes body.keys, "ReplyToAddresses"
    end

    def test_signs_the_sent_request_with_the_configured_options
      config = Courrier::Configuration::ProviderConfig.new
      config.region = "eu-west-1"
      config.access_key_id = "key_id"
      config.secret_access_key = "secret"

      provider = Ses.new(options: @provider.instance_variable_get(:@options), provider_options: config)
      credentials, signed, sent = deliver_with_fake_signer(provider)

      assert_equal({service: "ses", region: "eu-west-1", access_key_id: "key_id", secret_access_key: "secret", session_token: nil}, credentials)
      assert_equal "https://email.eu-west-1.amazonaws.com/v2/email/outbound-emails", sent.uri.to_s
      assert_equal sent.body, signed[:body]
      assert_equal "application/json", signed[:headers]["content-type"]
    end

    def test_is_available_through_provider_registry
      mock_provider = Minitest::Mock.new
      mock_provider.expect(:deliver, nil)

      Ses.stub :new, mock_provider do
        Courrier::Email::Provider.new(
          provider: "ses",
          api_key: "test_key",
          options: @provider.instance_variable_get(:@options)
        ).deliver
      end

      mock_provider.verify
    end

    private

    # aws-sigv4 is an optional dependency, so stand in for its signer
    def deliver_with_fake_signer(provider)
      credentials = signed = sent = nil

      signer = Object.new
      signer.define_singleton_method(:sign_request) do |**request|
        signed = request
        Struct.new(:headers).new({})
      end

      signer_class = Class.new
      signer_class.define_singleton_method(:new) do |**options|
        credentials = options
        signer
      end

      http = Object.new
      http.define_singleton_method(:request) do |request|
        sent = request
        Net::HTTPNoContent.new("1.1", "204", "No Content")
      end

      Object.const_set(:Aws, Module.new { const_set(:Sigv4, Module.new { const_set(:Signer, signer_class) }) })
      provider.define_singleton_method(:require) { |_| true }

      Net::HTTP.stub(:start, ->(*, &block) { block.call(http) }) { provider.deliver }

      [credentials, signed, sent]
    ensure
      Object.send(:remove_const, :Aws) if Object.const_defined?(:Aws)
    end
  end
end
