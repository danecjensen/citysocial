module News
  # One page per named topic section (Housing, Transportation, ...). Read-only
  # and public, like the rest of the paper.
  class TopicSectionsController < PlatformCore::BaseController
    STORY_LIMIT = 30

    def show
      @topic_section = News::TopicSection.find(params[:slug])
      @stories = @topic_section.stories.limit(STORY_LIMIT).to_a
    end
  end
end
