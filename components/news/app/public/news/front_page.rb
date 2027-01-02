module News
  # Read-only public API for other modules (for example a "Today in Austin"
  # strip on the home feed). Returns plain values, never ActiveRecord models.
  module FrontPage
    Headline = Data.define(:headline, :path, :section, :published_on)

    module_function

    def latest(limit: 3)
      News::Story.headlines.latest.limit(limit).map do |story|
        Headline.new(
          headline: story.headline,
          path: "/news/s/#{story.id}",
          section: story.section_label,
          published_on: story.published_on
        )
      end
    end
  end
end
