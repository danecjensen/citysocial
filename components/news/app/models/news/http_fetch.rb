require "net/http"

module News
  # Minimal GET client for public sources. Short timeouts, a size cap and an
  # honest User-Agent; any failure raises News::FetchError so News::Sync can
  # isolate one broken source from the rest.
  module HttpFetch
    module_function

    USER_AGENT = "CitySocial news sync (+https://atxatx.com)".freeze
    MAX_BYTES = 5 * 1024 * 1024
    MAX_REDIRECTS = 3

    def get(url, params: {}, headers: {}, redirects: 0)
      uri = URI.parse(url)
      uri.query = URI.encode_www_form(params) if params.any?
      raise FetchError, "refusing non-https URL #{uri}" unless uri.is_a?(URI::HTTPS)

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 10, read_timeout: 20) do |http|
        request = Net::HTTP::Get.new(uri)
        request["User-Agent"] = USER_AGENT
        request["Accept"] = "application/json, application/rss+xml, application/xml;q=0.9, */*;q=0.5"
        headers.each { |k, v| request[k] = v }
        http.request(request)
      end

      case response
      when Net::HTTPSuccess
        body = response.body.to_s
        raise FetchError, "response from #{uri.host} is too large" if body.bytesize > MAX_BYTES

        body
      when Net::HTTPRedirection
        raise FetchError, "too many redirects from #{uri.host}" if redirects >= MAX_REDIRECTS

        get(URI.join(uri.to_s, response["location"]).to_s, headers: headers, redirects: redirects + 1)
      else
        raise FetchError, "#{uri.host} answered HTTP #{response.code}"
      end
    rescue SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, Net::HTTPBadResponse => e
      raise FetchError, "#{e.class}: #{e.message}"
    end
  end
end
