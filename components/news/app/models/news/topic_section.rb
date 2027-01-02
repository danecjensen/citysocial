module News
  # A named section of the paper with its own page at /news/topics/:slug.
  # Sections are groupings of topics that stories already carry (council tags
  # from the open data, department names from the city's news releases), so
  # adding or changing one needs no migration and no re-sync.
  TopicSection = Data.define(:slug, :name, :description, :topics, :story_section) do
    def self.all = self::ALL

    def self.find(slug)
      all.find { |section| section.slug == slug } ||
        raise(ActiveRecord::RecordNotFound, "no news topic section #{slug.inspect}")
    end

    def stories
      matching = News::Story.tagged_any(topics)
      matching = matching.or(News::Story.in_section(story_section)) if story_section
      matching.latest
    end

    # Whether a loaded story belongs here; the same rule as #stories.
    def covers?(story)
      topics.intersect?(story.topics) || (story_section.present? && story.section == story_section)
    end
  end

  # story_section also pulls in a whole News::Story section, tagged or not.
  TopicSection::ALL = [
    TopicSection.new(
      slug: "housing", name: "Housing",
      description: "Affordable housing, zoning and what gets built where.",
      topics: ["Housing", "Affordable Housing", "Zoning"], story_section: nil
    ),
    TopicSection.new(
      slug: "transportation", name: "Transportation",
      description: "Streets, transit and getting around Austin.",
      topics: ["Transportation", "Transportation Public Works"], story_section: nil
    ),
    TopicSection.new(
      slug: "parks", name: "Parks",
      description: "Parkland, trails and recreation.",
      topics: ["Parkland", "Parks", "Parks Recreation"], story_section: nil
    ),
    TopicSection.new(
      slug: "public-safety", name: "Public Safety",
      description: "Police, fire, EMS and emergency management.",
      topics: ["Public Safety"], story_section: "public_safety"
    )
  ].freeze
end
