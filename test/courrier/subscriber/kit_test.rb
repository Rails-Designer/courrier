require "test_helper"
require "courrier/subscriber/kit"

class Courrier::Subscriber::KitTest < Minitest::Test
  def setup
    @provider = Courrier::Subscriber::Kit.new(api_key: "test_key")
  end

  def teardown
    Courrier.configuration = Courrier::Configuration.new
  end

  def test_destroy_sends_the_configured_api_secret
    Courrier.configure do |config|
      config.subscriber = {provider: "kit", api_key: "test_key", api_secret: "test_secret"}
    end

    assert_equal "test_secret", capture_body { @provider.destroy("subscriber@example.com") }["api_secret"]
  end

  def test_destroy_falls_back_to_api_key_without_api_secret
    Courrier.configure do |config|
      config.subscriber = {provider: "kit", api_key: "test_key"}
    end

    assert_equal "test_key", capture_body { @provider.destroy("subscriber@example.com") }["api_secret"]
  end

  private

  def capture_body
    body = nil
    handler = ->(_method, _url, request_body = nil) { body = request_body }

    @provider.stub(:request, handler) { yield }

    body
  end
end
