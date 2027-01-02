module News
  # A resident's own front page: the topic sections and Council members they
  # picked, and every story that matches any of them. The picks are just slugs,
  # so they fit in a browser cookie and need no table or login. Slugs that no
  # longer match a section or member are ignored.
  class Paper
    attr_reader :topic_sections, :council_members

    # Reads the JSON written by #to_json. A missing, damaged or hand-edited
    # value gives an empty paper, never an error.
    def self.load(json)
      picks = JSON.parse(json.to_s)
      picks.is_a?(Hash) ? new(topics: picks["topics"], members: picks["members"]) : new
    rescue JSON::ParserError
      new
    end

    def initialize(topics: [], members: [])
      topics = Array.wrap(topics)
      members = Array.wrap(members)
      @topic_sections = News::TopicSection.all.select { |section| topics.include?(section.slug) }
      @council_members = members.any? ? News::CouncilMember.all.select { |m| members.include?(m.slug) } : []
    end

    delegate :empty?, to: :picks

    def topic_slugs = topic_sections.map(&:slug)

    def member_slugs = council_members.map(&:slug)

    def pick_names = picks.map(&:name)

    def stories
      return News::Story.none if empty?

      picks.map { |pick| pick.stories.unscope(:order) }.reduce(:or).latest
    end

    # The names of the picks that put this story in the paper.
    def reasons_for(story)
      sections = topic_sections.select { |section| section.covers?(story) }
      members = council_members & News::CouncilMember.for_story(story)
      (sections + members).map(&:name)
    end

    def to_json(*)
      { topics: topic_slugs, members: member_slugs }.to_json
    end

    private

    def picks = topic_sections + council_members
  end
end
