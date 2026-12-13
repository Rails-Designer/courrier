# frozen_string_literal: true

module Courrier
  class Email
    module Providers
      class Loops < Base
        def self.config_options = %w[transactional_id]

        ENDPOINT_URL = "https://app.loops.so/api/v1/transactional"

        def body
          {
            "email" => recipient_email,
            "transactionalId" => @provider_options.transactional_id || raise(Courrier::ArgumentError, "Loops requires a `transactionalId`"),
            "dataVariables" => data_variables
          }.compact
        end

        private

        def default_headers
          {
            "Authorization" => "Bearer #{@api_key}"
          }
        end

        # Loops takes a bare address in `email` and has no field for a display name.
        def recipient_email
          address_list(@options.to)&.map { |recipient| recipient["email"] }&.join(", ")
        end

        def data_variables = @context_options.compact
      end
    end
  end
end
