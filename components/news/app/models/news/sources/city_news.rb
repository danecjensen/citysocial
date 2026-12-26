module News
  module Sources
    # The City of Austin's official news release feed (RSS 2.0). We keep the
    # headline, a short plain-text summary and the link to the city's page.
    class CityNews
      KEY = "austin_city_news".freeze
      ENDPOINT = "https://www.austintexas.gov/site/news/rss.xml".freeze
      SOURCE_LABEL = "City of Austin News".freeze

      PUBLIC_SAFETY = %w[police fire ems atcems emergency-management homeland-security].freeze
      HEALTH = %w[health austin-public-health].freeze

      def initialize(http: News::HttpFetch)
        @http = http
      end

      def key = KEY

      def fetch_stories
        self.class.parse(@http.get(ENDPOINT))
      end

      def self.parse(body)
        doc = Nokogiri::XML(body.to_s)
        items = doc.xpath("//channel/item")
        raise News::FetchError, "no RSS items found" if items.empty? && doc.xpath("//channel").empty?

        items.filter_map { |item| story_attrs(item) }
      end

      def self.story_attrs(item)
        title = News::Text.plain(item.at_xpath("title")&.text)
        link = item.at_xpath("link")&.text.to_s.strip
        return if title.blank? || !link.match?(%r{\Ahttps?://}i)

        department = department_for(link)
        {
          source: KEY,
          external_id: (item.at_xpath("guid")&.text.presence || link).strip,
          section: section_for(department),
          headline: title.truncate(300, separator: " ", omission: "…"),
          summary: News::Text.clip(item.at_xpath("description")&.text, 400).presence,
          url: link,
          published_at: parse_time(item.at_xpath("pubDate")&.text) || Time.current,
          topics: department ? [department.tr("-", " ").titleize] : [],
          details: { "source_label" => SOURCE_LABEL, "kind" => "City news release" }
        }
      end

      # First path segment of the city's URL names the department:
      # /police/news/... or /health/news/...
      def self.department_for(link)
        segment = URI.parse(link).path.to_s.split("/").compact_blank.first
        segment unless segment.nil? || %w[news site node].include?(segment)
      rescue URI::InvalidURIError
        nil
      end

      def self.section_for(department)
        return "public_safety" if PUBLIC_SAFETY.include?(department)
        return "health" if HEALTH.include?(department)

        "city_news"
      end

      # The feed writes dates as "November 25, 2026" rather than RFC 822, so
      # parse loosely in Austin time.
      def self.parse_time(value)
        return if value.blank?

        Time.find_zone!(News::Story::TIME_ZONE).parse(value.to_s.strip)
      rescue ArgumentError
        nil
      end
    end
  end
end
