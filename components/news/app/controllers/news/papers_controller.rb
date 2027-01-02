module News
  # "My paper": a front page built from the topics and Council members a
  # resident picks. Public like the rest of the paper, so the picks live in the
  # browser's cookie rather than on an account.
  class PapersController < PlatformCore::BaseController
    COOKIE = :news_paper
    STORY_LIMIT = 30

    before_action :load_paper, only: %i[show edit]

    def show
      return render_picker if @paper.empty?

      @stories = @paper.stories.limit(STORY_LIMIT).to_a
    end

    def edit
      render_picker
    end

    def update
      paper = News::Paper.new(topics: picks(:topics), members: picks(:members))
      if paper.empty?
        cookies.delete(COOKIE)
      else
        cookies[COOKIE] = { value: paper.to_json, expires: 1.year, httponly: true, same_site: :lax }
      end
      PlatformCore::EventBus.publish("news.paper_customized", user_id: current_user&.id,
                                                              topics_count: paper.topic_sections.size,
                                                              members_count: paper.council_members.size)
      notice = paper.empty? ? "Your picks are cleared." : "Your paper is ready."
      redirect_to paper_path, status: :see_other, notice: notice
    end

    private

    def load_paper
      @paper = News::Paper.load(cookies[COOKIE])
    end

    def render_picker
      @council_members = News::CouncilMember.all
      render :edit
    end

    def picks(key)
      Array.wrap(params[key]).grep(String)
    end
  end
end
