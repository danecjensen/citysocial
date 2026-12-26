module News
  module Sources
    # City of Austin "Council Items Update Report" (CIUR) on the city's open
    # data portal: every policy directive Council adopted since February 2024,
    # with the department's latest status note. Each council item becomes one
    # City Hall story that moves back to the top whenever its status changes.
    #
    # Dataset: https://data.austintexas.gov/d/sich-49ay (public open data,
    # read through Socrata's documented SODA API).
    class CouncilFollowups
      KEY = "austin_council_followups".freeze
      ENDPOINT = "https://data.austintexas.gov/resource/sich-49ay.json".freeze
      DATASET_URL = "https://data.austintexas.gov/d/sich-49ay".freeze
      SOURCE_LABEL = "City of Austin Council Items Update Report".freeze
      LIMIT = 50

      LEADING_ACTION = /\A(?:approve|adopt|consider)\s+(?:an?|the)\s+(?:resolution|ordinance)\s+/i

      def initialize(http: News::HttpFetch)
        @http = http
      end

      def key = KEY

      def fetch_stories
        headers = {}
        headers["X-App-Token"] = ENV["SOCRATA_APP_TOKEN"] if ENV["SOCRATA_APP_TOKEN"].present?
        body = @http.get(ENDPOINT, params: {
                           "$order" => "current_status_updated DESC",
                           "$where" => "current_status_updated IS NOT NULL",
                           "$limit" => LIMIT
                         }, headers: headers)
        self.class.parse(body)
      end

      def self.parse(body)
        rows = JSON.parse(body)
        raise News::FetchError, "expected a JSON array" unless rows.is_a?(Array)

        rows.filter_map { |row| story_attrs(row) if row.is_a?(Hash) }
      rescue JSON::ParserError => e
        raise News::FetchError, "invalid JSON: #{e.message}"
      end

      def self.story_attrs(row)
        number = row["request_number"].to_s.strip
        posting = News::Text.plain(row["posting_language"])
        return if number.blank? || posting.blank?

        {
          source: KEY,
          external_id: number,
          section: "city_hall",
          headline: headline_for(posting),
          summary: News::Text.clip(row["current_status"].presence || "The city has not posted a status update yet.",
                                   600),
          url: item_url(row),
          published_at: parse_time(row["current_status_updated"]) || parse_time(row["agenda_date"]) || Time.current,
          topics: row["tags"].to_s.split(/[,;]/).map(&:strip).compact_blank.first(6),
          details: {
            "source_label" => SOURCE_LABEL,
            "kind" => "Council follow-up",
            "data_url" => DATASET_URL,
            "request_type" => row["request_type"].presence,
            "council_date" => parse_time(row["agenda_date"])&.to_date&.iso8601,
            "sponsor" => row["sponsor"].presence,
            "co_sponsors" => row["co_sponsor"].presence,
            "lead_department" => row["lead_dept"].presence,
            "item_status" => row["status"].presence
          }.compact
        }
      end

      def self.headline_for(posting)
        text = posting.sub(LEADING_ACTION, "")
        text = text[0].upcase + text[1..] if text.present?
        text.truncate(160, separator: " ", omission: "…")
      end

      # The dataset links each item to its anchor on the council meeting page,
      # sometimes over plain http. Prefer https for the city's own site.
      def self.item_url(row)
        url = row.dig("attachments", "url").to_s.strip
        url = url.sub(%r{\Ahttp://(www\.)?austintexas\.gov}i, "https://www.austintexas.gov")
        url.match?(%r{\Ahttps?://}i) ? url : DATASET_URL
      end

      # Socrata calendar_date values are floating timestamps; read them as
      # Austin local time.
      def self.parse_time(value)
        return if value.blank?

        Time.find_zone!(News::Story::TIME_ZONE).parse(value.to_s)
      rescue ArgumentError
        nil
      end
    end
  end
end
