require "test_helper"

module Courrier::Email::Providers
  class LoopsTest < Minitest::Test
    def test_sends_only_the_email_address_of_a_named_recipient
      assert_equal "jane@example.com", body_for("Jane Doe <jane@example.com>")["email"]
      assert_equal "jane@example.com", body_for("\"Doe, Jane\" <jane@example.com>")["email"]
    end

    def test_keeps_a_plain_address
      assert_equal "jane@example.com", body_for("jane@example.com")["email"]
    end

    private

    def body_for(to)
      email = TestEmail.new(from: "devs@railsdesigner.com", to: to)
      options = {transactional_id: "template"}

      Loops.new(api_key: "test_key", options: email.options, provider_options: Struct.new(*options.keys).new(*options.values)).body
    end
  end
end
