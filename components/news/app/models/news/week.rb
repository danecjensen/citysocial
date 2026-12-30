module News
  # One Monday-to-Sunday week at City Hall, in Austin time: the Council
  # meetings held or announced in it and every follow-up the city updated in it.
  # A follow-up belongs to the week of its latest update, so it leaves an older
  # week when its status changes again.
  class Week
    attr_reader :starts_on

    def self.current
      new(today)
    end

    def self.today
      Time.current.in_time_zone(News::Story::TIME_ZONE).to_date
    end

    # The week containing the given ISO date. Unreadable dates and weeks that
    # haven't started are not found.
    def self.find(value)
      week = new(Date.iso8601(value.to_s))
      raise ActiveRecord::RecordNotFound, "week #{value.inspect} hasn't started" if week.starts_on > today

      week
    rescue Date::Error
      raise ActiveRecord::RecordNotFound, "no week for #{value.inspect}"
    end

    def initialize(date)
      @starts_on = date.beginning_of_week
    end

    def ends_on = starts_on + 6
    def current? = starts_on == self.class.current.starts_on
    def previous = self.class.new(starts_on - 7)
    def next = self.class.new(starts_on + 7)
    def to_param = starts_on.iso8601

    def meetings
      @meetings ||= begin
        all = city_hall.where(source: News::Sources::CouncilMeetings::KEY)
        held = all.where("details->>'council_date' BETWEEN ? AND ?", starts_on.iso8601, ends_on.iso8601)
        held.or(all.where(published_at: time_range)).order(Arel.sql("details->>'council_date'")).to_a
      end
    end

    def updates
      @updates ||= city_hall.where.not(source: News::Sources::CouncilMeetings::KEY)
                            .where(published_at: time_range).latest.to_a
    end

    # Council's own topic tags are missing from most items, while the lead
    # department is on nearly all of them, so that is what groups the page.
    # Busiest department first, then by name; items without one come last.
    def updates_by_department
      updates.group_by(&:department_label).sort_by { |name, stories| [name ? 0 : 1, -stories.size, name.to_s] }
    end

    def closed_count
      updates.count(&:closed?)
    end

    def empty?
      meetings.empty? && updates.empty?
    end

    # The newest earlier week with a story published in it, or nil.
    def latest_earlier_with_stories
      story = city_hall.where(published_at: ...time_range.begin).latest.first
      self.class.new(story.published_on) if story
    end

    private

    def city_hall
      News::Story.in_section("city_hall")
    end

    def time_range
      starts_on.in_time_zone(News::Story::TIME_ZONE)...(starts_on + 7).in_time_zone(News::Story::TIME_ZONE)
    end
  end
end
