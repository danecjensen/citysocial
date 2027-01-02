module News
  # Recent zoning cases, optionally for one Council district. Read-only and
  # public, like the rest of the paper.
  class ZoningCasesController < PlatformCore::BaseController
    CASE_LIMIT = 50
    DISTRICTS = ("1".."10").to_a.freeze

    def index
      @district = params[:district].presence_in(DISTRICTS)
      cases = News::Story.in_section(News::Story::ZONING).latest
      cases = cases.in_council_district(@district) if @district
      @cases = cases.limit(CASE_LIMIT).to_a
    end
  end
end
