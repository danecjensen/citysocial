module News
  # A Council member who sponsored or co-sponsored at least one stored story.
  # Read from the stories themselves, so a newly elected member shows up with
  # their first item and nobody has to maintain a roster or district map here.
  CouncilMember = Data.define(:source_name) do
    # The open data writes names as "Last, First" and lists several members as
    # "Last, First, Last, First".
    def self.parse(names)
      names.to_s.split(",").map(&:squish).each_slice(2).filter_map do |last, first|
        new(source_name: "#{last}, #{first}") if last.present? && first.present?
      end
    end

    def self.for_story(story)
      [story.details["sponsor"], story.details["co_sponsors"]].flat_map { |names| parse(names) }.uniq
    end

    def self.all
      News::Story.pluck(Arel.sql("DISTINCT details->>'sponsor'"), Arel.sql("details->>'co_sponsors'"))
                 .flatten.flat_map { |names| parse(names) }.uniq.sort_by(&:source_name)
    end

    def name = source_name.split(", ", 2).reverse.join(" ")

    def slug = name.parameterize

    def stories
      pattern = "%, #{News::Story.sanitize_sql_like(source_name)}, %"
      News::Story.where("concat(', ', details->>'sponsor', ', ') LIKE :name " \
                        "OR concat(', ', details->>'co_sponsors', ', ') LIKE :name", name: pattern)
    end
  end
end
