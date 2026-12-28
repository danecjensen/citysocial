module News
  # One newspaper story: a headline, a short summary and a link to the public
  # source. Stories are written only by News::Sync from public data; residents
  # never write them, so there is no ownership or moderation here.
  class Story < ApplicationRecord
    TIME_ZONE = "America/Chicago".freeze

    SECTIONS = {
      "city_hall" => "City Hall",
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
