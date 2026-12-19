require "resolv"

# POST на адрес, который указал мерчант. Не пускает во внутреннюю сеть (SSRF):
# проверяет все IP хоста и соединяется именно с проверенным, без редиректов.
module SafeHttp
  class Error < StandardError; end

  BLOCKED = %w[
    0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 127.0.0.0/8 169.254.0.0/16 172.16.0.0/12 192.0.0.0/24 192.168.0.0/16
    198.18.0.0/15 224.0.0.0/4 240.0.0.0/4 ::/128 ::1/128 64:ff9b::/96 fc00::/7 fe80::/10 ff00::/8
  ].map { |range| IPAddr.new(range) }.freeze

  module_function

  def post(url, body, headers = {})
    uri = URI.parse(url)
    raise Error, "unsupported URL" unless uri.is_a?(URI::HTTP) && uri.host

    http = Net::HTTP.new(uri.hostname, uri.port, nil)
    http.ipaddr = resolve(uri.hostname)
    http.use_ssl = uri.scheme == "https"
    http.open_timeout = 5
    http.read_timeout = 10
    http.max_retries = 0
    request = Net::HTTP::Post.new(uri.request_uri, { "Content-Type" => "application/json" }.merge(headers))
    request.body = body
    # Тело ответа не читаем: нужен только код, а размер ответа контролирует мерчант.
    http.start { |connection| connection.request(request) { |response| return response.code.to_i } }
  rescue URI::InvalidURIError, SystemCallError, SocketError, Timeout::Error, OpenSSL::SSL::SSLError, EOFError,
         Net::ProtocolError, Net::HTTPBadResponse => e
    raise Error, "#{e.class}: #{e.message}"
  end

  def resolve(host)
    addresses = Addrinfo.getaddrinfo(host, nil, nil, :STREAM).map { |info| IPAddr.new(info.ip_address.split("%").first) }
    raise Error, "host not found" if addresses.empty?

    unless Rails.configuration.x.allow_private_webhooks
      raise Error, "private address is not allowed" if addresses.any? { |ip| blocked?(ip) }
    end
    addresses.first.to_s
  end

  def blocked?(address)
    address = address.native
    BLOCKED.any? { |range| range.family == address.family && range.include?(address) }
  end
end
