class ApplicationContract < Dry::Validation::Contract
  MAX_AMOUNT = 10**15

  register_macro(:webhook_url) do
    next unless key? && value

    uri = URI.parse(value) rescue nil
    schemes = Rails.configuration.x.allow_private_webhooks ? %w[http https] : %w[https]
    valid = uri.is_a?(URI::HTTP) && schemes.include?(uri.scheme) && uri.host.present? && uri.userinfo.nil?
    key.failure("must be a valid #{schemes.last} URL") unless valid
  end
end
