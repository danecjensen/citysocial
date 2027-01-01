module News
  module Sources
    # Zoning cases filed with the City of Austin: requests to change what can be
    # built on a property, each with its current status. One case is one story,
    # dated by when it was filed so that a clerical update never moves it.
    #
    # Dataset: https://data.austintexas.gov/d/edir-dcnf (Public Domain, read
    # through Socrata's documented SODA API). It also holds the names, addresses
    # and phone numbers of applicants and owners. FIELDS must never ask for them.
    class ZoningCases
      KEY = "austin_zoning_cases".freeze
      ENDPOINT = "https://data.austintexas.gov/resource/edir-dcnf.json".freeze
      DATASET_URL = "https://data.austintexas.gov/d/edir-dcnf".freeze
      SOURCE_LABEL = "City of Austin Zoning Cases (open data)".freeze
      LIMIT = 200

      FIELDS = %w[
        folderrsn case_number case_name sub_type detailed_status description_of_work existing_zoning
        proposed_zoning site_address council_district application_start_date link
      ].freeze

      # The dataset's sub_type => what we call it. Other kinds (disannexation,
      # utility districts, view corridors) are not requests to change zoning.
      KINDS = {
        "Zoning/Rezoning" => "Rezoning",
        "Historical" => "Historic zoning",
        "Planned Unit Development (PUD)" => "Planned development",
        "Planned Development Agreement (PDA)" => "Planned development",
        "Amended Neighborhood Plan" => "Neighborhood plan change"
      }.freeze

      # Case names often end by repeating the kind: "Duval Flats Rezoning".
      REPEATED_KIND = /[\s-]+(?:rezoning|historic zoning|NPA)\z/i

      # Street words that stay in capitals when an address is title-cased.
      ADDRESS_CAPITALS = %w[N S E W NB SB EB WB SVRD US IH FM RM].freeze

      def initialize(http: News::HttpFetch)
        @http = http
      end

      def key = KEY

      # Newest status change first, so a case filed long ago still gets its
      # final status as long as the sync runs every few weeks.
      def fetch_stories
        headers = {}
        headers["X-App-Token"] = ENV["SOCRATA_APP_TOKEN"] if ENV["SOCRATA_APP_TOKEN"].present?
        kinds = KINDS.keys.map { |kind| "'#{kind}'" }.join(",")
        body = @http.get(ENDPOINT, params: {
                           "$select" => FIELDS.join(","),
                           "$where" => "sub_type in(#{kinds}) AND application_start_date IS NOT NULL",
                           "$order" => "status_date DESC",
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
        id = row["folderrsn"].to_s.strip
        name = News::Text.plain(row["case_name"]).sub(REPEATED_KIND, "")
        kind = KINDS[row["sub_type"]]
        filed = parse_time(row["application_start_date"])
        return if id.blank? || name.blank? || kind.nil? || filed.nil?

        {
          source: KEY,
          external_id: id,
          section: News::Story::ZONING,
          headline: "#{kind}: #{name}".truncate(300, separator: " ", omission: "…"),
          summary: summary_for(row).presence,
          url: case_url(row["link"]),
          published_at: filed,
          topics: [],
          details: details_for(row, kind, filed)
        }
      end

      def self.details_for(row, kind, filed)
        {
          "source_label" => SOURCE_LABEL,
          "kind" => kind,
          "data_url" => DATASET_URL,
          "case_number" => row["case_number"].presence,
          "case_status" => row["detailed_status"].presence,
          "filed_on" => filed.to_date.iso8601,
          "address" => address_for(row["site_address"]),
          "council_district" => row["council_district"].presence&.to_s,
          "existing_zoning" => News::ZoningCode.describe(row["existing_zoning"]),
          "proposed_zoning" => News::ZoningCode.describe(row["proposed_zoning"])
        }.compact
      end

      # The city's own one-line description, with its "NPA" shorthand spelled out.
      def self.summary_for(row)
        News::Text.clip(row["description_of_work"], 400).gsub(/\band? NPA\b/, "a neighborhood plan amendment")
      end

      # "4210 S CONGRESS   , AUSTIN,TX 78745" => "4210 S Congress"
      def self.address_for(value)
        street = value.to_s.split(",").first.to_s.squish
        street.split.map { |word| ADDRESS_CAPITALS.include?(word) ? word : word.capitalize }.join(" ").presence
      end

      # Link only to the city's own permit site; otherwise to the dataset.
      def self.case_url(value)
        uri = URI.parse(value.to_s.strip)
        uri.is_a?(URI::HTTPS) && uri.host.to_s.end_with?(".austintexas.gov") ? uri.to_s : DATASET_URL
      rescue URI::InvalidURIError
        DATASET_URL
      end

      def self.parse_time(value)
        return if value.blank?

        Time.find_zone!(News::Story::TIME_ZONE).parse(value.to_s)
      rescue ArgumentError
        nil
      end
    end
  end
end
