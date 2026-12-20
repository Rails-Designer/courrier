# frozen_string_literal: true

module Courrier
  class Email
    module Providers
      class Userlist < Base
        def self.config_options = %w[theme]

        ENDPOINT_URL = "https://push.userlist.com/messages"

        def body
          {
            "from" => @options.from,
            "to" => @options.to,
            "subject" => @options.subject,
            "body" => body_document
          }.compact.merge(provider_options)
        end

        private

        def default_headers
          {
            "Authorization" => "Push #{@api_key}"
          }
        end

        def body_document
          html = !@options.html.to_s.empty?
          text = !@options.text.to_s.empty?

          if html && text
            multipart_document
          elsif html
            html_document
          elsif text
            text_document
          end
        end

        def provider_options
          {"theme" => nil}.merge(@provider_options)
        end

        def multipart_document
          {
            "type" => "multipart",
            "content" => [
              html_document,
              text_document
            ]
          }
        end

        def html_document
          {
            "type" => "html",
            "content" => @options.html
          }
        end

        def text_document
          {
            "type" => "text",
            "content" => @options.text
          }
        end
      end
    end
  end
end
