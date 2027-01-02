module News
  # "This week at City Hall": one page per week, read-only and public like the
  # rest of the paper. Every week has one address, named by its Monday.
  class WeeksController < PlatformCore::BaseController
    def show
      @week = params[:date] ? News::Week.find(params[:date]) : News::Week.current
      return redirect_to(week_path(@week)) if params[:date] && params[:date] != @week.to_param

      @earlier = @week.latest_earlier_with_stories
    end
  end
end
