module News
  module Sources
    # City Council meetings from the City Clerk's public pages. The meeting
    # information center lists the next and most recent meetings; each regular
    # meeting's page lists every agenda item. A meeting becomes one City Hall
    # story once its agenda is posted, and is refreshed while the city lists it.
    class CouncilMeetings
      KEY = "austin_council_meetings".freeze
      SITE = "https://www.austintexas.gov".freeze
      LISTING_URL = "#{SITE}/council/meetings".freeze
      SOURCE_LABEL = "City of Austin, Office of the City Clerk".freeze
      TOPIC = "Council Meetings".freeze
      MAX_MEETINGS = 4

      # /council/2026/20261203-reg; other suffixes are work sessions,
      # committees and special called meetings.
      MEETING_PATH = %r{/council/\d{4}/(\d{8})-(\w+)\z}
      REGULAR = "reg".freeze

      def initialize(http: News::HttpFetch, logger: Rails.logger)
        @http = http
        @logger = logger
      end

      def key = KEY

      # One unreadable meeting page is logged and skipped. If none can be read
      # the source fails, so the sync reports it.
      def fetch_stories
        errors = []
        paths = self.class.regular_meeting_paths(@http.get(LISTING_URL))
        stories = paths.filter_map do |path|
          self.class.parse_meeting(@http.get("#{SITE}#{path}"), path)
        rescue News::FetchError => e
          errors << e
          @logger.warn("event=news_meeting_failed path=#{path} error=#{e.message.inspect}")
          nil
        end
        raise errors.first if errors.any? && errors.size == paths.size

        stories
      end

      # Newest first. Only the path is kept, so a link can never send the sync
      # to another host.
      def self.regular_meeting_paths(body)
        paths = Nokogiri::HTML(body.to_s, nil, "UTF-8").css("a[href]")
                        .filter_map { |link| link["href"].strip[MEETING_PATH] }.uniq
        raise News::FetchError, "no council meetings listed" if paths.empty?

        paths.select { |path| path[MEETING_PATH, 2] == REGULAR }.sort.reverse.first(MAX_MEETINGS)
      end

      # Story attributes, or nil while the city has not posted the agenda.
      def self.parse_meeting(body, path)
        page = Nokogiri::HTML(body.to_s, nil, "UTF-8").at_css("#edims")
        raise News::FetchError, "no meeting content at #{path}" unless page

        url = "#{SITE}#{path}"
        items = agenda_items(page)
        return if items.empty?

        date = Date.strptime(path[MEETING_PATH, 1], "%Y%m%d")
        {
          source: KEY,
          external_id: path[MEETING_PATH, 1],
          section: "city_hall",
          headline: "City Council meeting on #{date.strftime('%B %-d, %Y')}: what's on the agenda",
          summary: summary_for(items),
          url: url,
          published_at: agenda_posted_at(page) || Time.current.in_time_zone(News::Story::TIME_ZONE).beginning_of_day,
          topics: [TOPIC],
          details: {
            "source_label" => SOURCE_LABEL,
            "kind" => "Council meeting",
            "council_date" => date.iso8601,
            "agenda_count" => items.size,
            "agenda" => items.select(&:kind).map { |item| item_details(item, url) }
          }
        }
      rescue Date::Error
        raise News::FetchError, "bad meeting date in #{path}"
      end

      def self.agenda_items(page)
        page.css("h3").filter_map do |heading|
          number = heading.text[/\A\s*Item\s+(\d+)\b/, 1]
          next unless number

          item = News::AgendaItem.new(number: number, posting: posting_after(heading))
          item if item.listed?
        end
      end

      # The posting language is the paragraphs between an item's heading and
      # its document list (h4) or the rule that ends the item.
      def self.posting_after(heading)
        paragraphs = []
        node = heading.next_element
        while node && %w[h3 h4 hr].exclude?(node.name)
          break if node.at_css('a[href="#top"]')

          paragraphs << node.to_html
          node = node.next_element
        end
        paragraphs.join(" ")
      end

      def self.item_details(item, url)
        { "number" => item.number, "kind" => item.kind, "title" => item.title,
          "url" => format("%<url>s#%<number>03d", url: url, number: item.number),
          "amount" => (item.largest_amount if item.kind == "money") }.compact
      end

      def self.summary_for(items)
        counts = items.map(&:kind).tally
        parts = [
          [counts["hearing"], "public hearing"], [counts["zoning"], "zoning case"], [counts["policy"], "policy item"]
        ].filter_map { |count, label| "#{count} #{label.pluralize(count)}" if count }
        total = "#{items.size} #{'item'.pluralize(items.size)} on the agenda"
        parts.any? ? "#{total}, including #{parts.to_sentence}." : "#{total}."
      end

      # Backup documents carry the day they were posted; the earliest is when
      # the agenda went up. Later documents never move the story.
      def self.agenda_posted_at(page)
        page.text.scan(%r{posted (\d{1,2}/\d{1,2}/\d{4})}).flatten.uniq
            .filter_map { |value| Date.strptime(value, "%m/%d/%Y") rescue nil } # rubocop:disable Style/RescueModifier
            .min&.in_time_zone(News::Story::TIME_ZONE)
      end
    end
  end
end
