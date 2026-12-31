module News
  # The one entry point that writes stories. It runs every public source,
  # upserts what each returns and keeps going when one source fails, so a
  # city site being down never stops the rest of the paper from updating.
  #
  #   News::Sync.call               # all sources
  #   News::Sync.call(sources: [News::Sources::CityNews.new])
  class Sync
    Result = Struct.new(:created, :updated, :unchanged, :invalid, :failures, keyword_init: true) do
      def ok? = failures.empty?

      def to_s
        line = "+#{created} created, #{updated} updated, #{unchanged} unchanged, #{invalid} invalid"
        failures.any? ? "#{line}; failed: #{failures.map { |f| "#{f[:source]} (#{f[:error]})" }.join('; ')}" : line
      end
    end

    def self.default_sources
      [
        News::Sources::CouncilFollowups.new,
        News::Sources::CouncilMeetings.new,
        News::Sources::CityNews.new,
        News::Sources::TransitAlerts.new
      ]
    end

    def self.call(sources: default_sources, logger: Rails.logger)
      new(sources, logger).call
    end

    def initialize(sources, logger)
      @sources = sources
      @logger = logger
    end

    def call
      result = Result.new(created: 0, updated: 0, unchanged: 0, invalid: 0, failures: [])

      @sources.each do |source|
        stories = source.fetch_stories
        stories.each { |attrs| record(result, attrs) }
      rescue News::FetchError => e
        result.failures << { source: source.key, error: e.message }
        @logger.warn("event=news_source_failed source=#{source.key} error=#{e.message.inspect}")
      end

      @logger.info("event=news_sync #{result}")
      result
    end

    private

    def record(result, attrs)
      outcome = News::Story.upsert_from!(attrs)
      result[outcome] += 1
    rescue ActiveRecord::RecordInvalid => e
      result.invalid += 1
      @logger.warn("event=news_story_invalid source=#{attrs[:source]} id=#{attrs[:external_id]} " \
                   "error=#{e.message.inspect}")
    end
  end
end
