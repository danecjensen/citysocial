module News
  module Sources
    # Capital Metro's GTFS-Realtime service alerts, published as open data on
    # the City of Austin's portal (dataset 9zu9-jwr2). CMTA's developer terms
    # describe its real-time data as "available for everyone to use, explore,
    # and share". Each current alert (a detour, closed stop, holiday schedule)
    # becomes one Around Town story that links back to the alert.
    #
    # The file is the GTFS-Realtime FeedMessage converted to JSON. Converters
    # write field names in camelCase or snake_case, so both are read.
    class TransitAlerts
      KEY = "capmetro_service_alerts".freeze
      ENDPOINT = "https://data.austintexas.gov/download/9zu9-jwr2/application/json".freeze
      DATASET_URL = "https://data.austintexas.gov/d/9zu9-jwr2".freeze
      ALERTS_PAGE = "https://www.capmetro.org/alerts".freeze
      SOURCE_LABEL = "Capital Metro service alerts (open data)".freeze
      TOPICS = %w[Transit Transportation].freeze
      LIMIT = 30

      def initialize(http: News::HttpFetch)
        @http = http
      end

      def key = KEY

      def fetch_stories
        self.class.parse(@http.get(ENDPOINT))
      end

      def self.parse(body, now: Time.current)
        feed = JSON.parse(body)
        entities = feed.is_a?(Hash) ? (feed["entity"] || feed["entities"]) : nil
        raise News::FetchError, "expected a GTFS-Realtime feed with an entity list" unless entities.is_a?(Array)

        feed_time = epoch(field(feed["header"], "timestamp"))
        entities.filter_map { |entity| story_attrs(entity, feed_time, now) if entity.is_a?(Hash) }.first(LIMIT)
      rescue JSON::ParserError => e
        raise News::FetchError, "invalid JSON: #{e.message}"
      end

      def self.story_attrs(entity, feed_time, now)
        alert = entity["alert"]
        id = entity["id"].to_s.strip
        return unless alert.is_a?(Hash) && id.present?
        return if field(entity, "is_deleted") == true

        headline = translated(field(alert, "header_text"))
        return if headline.blank?

        periods = Array(field(alert, "active_period")).grep(Hash)
        return if periods.any? && periods.all? { |p| (ends = epoch(p["end"])) && ends < now }

        starts = periods.filter_map { |p| epoch(p["start"]) }.min
        {
          source: KEY,
          external_id: id,
          section: "transit",
          headline: News::Text.clip(headline, 300),
          summary: News::Text.clip(translated(field(alert, "description_text")), 400).presence,
          url: alert_url(translated(field(alert, "url"))),
          published_at: starts || feed_time || now,
          topics: TOPICS,
          details: {
            "source_label" => SOURCE_LABEL,
            "kind" => "Transit alert",
            "data_url" => DATASET_URL,
            "effect" => humanize(field(alert, "effect")),
            "cause" => humanize(field(alert, "cause"))
          }.compact
        }
      end

      # GTFS-Realtime field, by its snake_case name or the camelCase form.
      def self.field(hash, snake)
        return unless hash.is_a?(Hash)

        hash.key?(snake) ? hash[snake] : hash[snake.camelize(:lower)]
      end

      # A TranslatedString: prefer English, else the first translation.
      def self.translated(value)
        return value if value.is_a?(String)

        translations = Array(field(value, "translation")).grep(Hash)
        chosen = translations.find { |t| t["language"].to_s.downcase.start_with?("en") } || translations.first
        chosen&.dig("text").to_s
      end

      # Only link to CapMetro's own site; otherwise point at its alerts page.
      def self.alert_url(url)
        uri = URI.parse(url.to_s.strip)
        host = uri.host.to_s.downcase
        capmetro = uri.is_a?(URI::HTTP) && (host == "capmetro.org" || host.end_with?(".capmetro.org"))
        capmetro ? uri.to_s.sub(/\Ahttp:/i, "https:") : ALERTS_PAGE
      rescue URI::InvalidURIError
        ALERTS_PAGE
      end

      def self.epoch(value)
        seconds = Integer(value.to_s, exception: false)
        Time.zone.at(seconds) if seconds&.positive?
      end

      def self.humanize(value)
        text = value.to_s.strip
        return if text.blank? || %w[UNKNOWN_CAUSE UNKNOWN_EFFECT OTHER_CAUSE OTHER_EFFECT].include?(text)

        text.tr("_", " ").downcase.capitalize
      end
    end
  end
end
