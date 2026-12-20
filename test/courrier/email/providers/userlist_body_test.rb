require "test_helper"

module Courrier::Email::Providers
  class UserlistBodyTest < Minitest::Test
    def test_sends_a_single_document_for_html_only_email
      assert_equal({"type" => "html", "content" => "<p>Test HTML Body</p>"}, body_document(html: "<p>Test HTML Body</p>"))
    end

    def test_sends_a_single_document_for_text_only_email
      assert_equal({"type" => "text", "content" => "Test Body"}, body_document(text: "Test Body"))
    end

    private

    def body_document(**attributes)
      options = Courrier::Email::Options.new(from: "devs@railsdesigner.com", to: "to@railsdesigner.com", **attributes)

      Userlist.new(api_key: "k", options: options, provider_options: {}).body["body"]
    end
  end
end
