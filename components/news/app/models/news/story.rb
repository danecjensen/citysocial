module News
  # One newspaper story: a headline, a short summary and a link to the public
  # source. Stories are written only by News::Sync from public data; residents
  # never write them, so there is no ownership or moderation here.
  class Story < ApplicationRecord
    TIME_ZONE = "America/Chicago".freeze

    ZONING = "zoning".freeze

    SECTIONS = {
      "city_hall" => "City Hall",
      ZONING => "Zoning",
      "city_news" => "City News",
      "public_safety" => "Public Safety",
      "health" => "Health"
    }.freeze

    SUMMARY_LIMIT = 1_000

    validates :source, :external_id, :headline, :url, :published_at, presence: true
    validates :section, inclusion: { in: SECTIONS.keys }
    validates :source, length: { maximum: 100 }
    validates :external_id, length: { maximum: 500 }, uniqueness: { scope: :source }
    validates :headline, length: { maximum: 300 }
    validates :summary, length: { maximum: SUMMARY_LIMIT }
    validates :url, length: { maximum: 2_048 }
    validate :url_is_http

    scope :latest, -> { order(published_at: :desc, id: :desc) }
    scope :in_section, ->(key) { where(section: key) }
    # Everything that can lead the paper. Zoning cases arrive several a week and
    # have their own page, so they stay out of the general headlines.
    scope :headlines, -> { where.not(section: ZONING) }
    scope :in_council_district, ->(number) { where("details->>'council_district' = ?", number.to_s) }
    scope :tagged, ->(topic) { where("? = ANY (topics)", topic) }

    scope :tagged_any, ->(topics) { where("topics && ARRAY[?]::varchar[]", topics) }

    # Inserts a new story or refreshes the existing one for the same
    # (source, external_id). Returns :created, :updated or :unchanged.
    def self.upsert_from!(attrs)
      story = find_or_initialize_by(source: attrs.fetch(:source), external_id: attrs.fetch(:external_id))
      story.assign_attributes(attrs.except(:source, :external_id))
      return :unchanged if story.persisted? && !story.changed?

      created = story.new_record?
      story.save!
      created ? :created : :updated
    end

    # The distinct topics in use, most common first, for the section nav.
    def self.top_topics(limit = 8)
      from("(SELECT unnest(topics) AS topic FROM news_stories) t")
        .group("topic").order(Arel.sql("COUNT(*) DESC, topic ASC")).limit(limit).pluck("topic")
    end

    # The soonest Council meeting from today on whose agenda is posted, or nil.
    def self.next_council_meeting
      where(source: News::Sources::CouncilMeetings::KEY)
        .where("details->>'council_date' >= ?", Time.current.in_time_zone(TIME_ZONE).to_date.iso8601)
        .order(Arel.sql("details->>'council_date'")).first
    end

    def council_date
      details["council_date"]&.to_date
    end

    def upcoming?
      council_date.present? && council_date >= Time.current.in_time_zone(TIME_ZONE).to_date
    end

    # The city marks a Council follow-up "Closed" once the work is reported done.
    def closed?
      details["item_status"].to_s.casecmp?("closed")
    end

    # "Austin Housing" => "Housing"; nil when the city names no department.
    def department_label
      details["lead_department"].to_s.delete_prefix("Austin ").strip.presence
    end

    # Agenda items worth a resident's attention, grouped by News::AgendaItem
    # kind in display order. Empty for anything but a Council meeting.
    def agenda_by_kind
      items = Array(details["agenda"]).group_by { |item| item["kind"] }
      News::AgendaItem::KINDS.keys.filter_map { |kind| [kind, items[kind]] if items[kind] }.to_h
    end

    # What residents are talking about when they respond to this story.
    def conversation_subject
      PlatformCore::Conversations::Subject.new(key: "news.story:#{id}", title: headline, path: "/news/s/#{id}")
    end

    def section_label
      SECTIONS.fetch(section)
    end

    def published_on
      published_at.in_time_zone(TIME_ZONE).to_date
    end

    def source_label
      details["source_label"].presence || source.humanize
    end

    private

    def url_is_http
      return if url.blank?

      uri = URI.parse(url)
      errors.add(:url, "must be an http(s) URL") unless uri.is_a?(URI::HTTP) && uri.host.present?
    rescue URI::InvalidURIError
      errors.add(:url, "is not a valid URL")
    end
  end
end
