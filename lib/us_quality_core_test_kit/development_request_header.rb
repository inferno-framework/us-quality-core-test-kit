# frozen_string_literal: true

module USQualityCoreTestKit
  module DevelopmentRequestHeader
    FIELD_NAME = /\A[!#$%&'*+.^_`|~a-zA-Z0-9-]+\z/
    MANAGED_HEADERS = %w[
      accept accept-charset accept-encoding authorization connection content-length content-type
      cookie host proxy-authorization transfer-encoding user-agent
    ].freeze
    WARNING = 'A custom development header is configured for this run. For production testing, clear the ' \
              '**Development request header** field and rerun the tests to verify the endpoint works without it.'

    class InvalidInput < Inferno::Exceptions::TestResultException
      def result
        'error'
      end
    end

    def self.for(test)
      input = test.development_request_header
      return if input.blank?

      name, value = input.split(':', 2)
      valid_format = FIELD_NAME.match?(name) && value.present? && !input.match?(/[\x00-\x08\x0a-\x1f\x7f]/)
      raise InvalidInput, 'Enter one development request header in the form `Header-Name: value`.' unless valid_format
      raise InvalidInput, "`#{name}` is reserved. Choose a different development request header." if MANAGED_HEADERS.include?(name.downcase)

      unless test.scratch[:development_request_header_warned]
        test.warning WARNING
        test.scratch[:development_request_header_warned] = true
      end

      { name => value.strip }
    end
  end
end
