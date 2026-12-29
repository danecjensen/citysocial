module News
  # The Austin newspaper's front page and story pages. Read-only: stories are
  # written by News::Sync from public sources, so there are no write actions
  # and no login requirement.
  class StoriesController < PlatformCore::BaseController
    PER_SECTION = 12

    def index
      @section = params[:section].presence_in(News::Story::SECTIONS.keys)
      @topic = params[:topic].to_s.strip.presence

      scope = News::Story.latest
      scope = scope.in_section(@section) if @section
      scope = scope.tagged(@topic) if @topic

      @lead = scope.first
      @city_hall = scope.in_section("city_hall").where.not(id: @lead&.id).limit(PER_SECTION)
      @around_town = scope.where.not(section: "city_hall").where.not(id: @lead&.id).limit(PER_SECTION)
      @topics = News::Story.top_topics
      @next_meeting = News::Story.next_council_meeting unless @section || @topic
    end

    def show
      @story = News::Story.find(params[:id])
    end
  end
end
