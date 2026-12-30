require "rails_helper"

RSpec.describe "News week at City Hall", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  # Wednesday of the week of Monday, December 7, 2026.
  before { travel_to Time.utc(2026, 12, 9, 18) }

  def austin(*parts)
    Time.find_zone!("America/Chicago").local(*parts)
  end

  def follow_up(headline, published_at, **details)
    create(:news_story, headline: headline, published_at: published_at, details: details.stringify_keys)
  end

  def meeting(date, published_at)
    create(:news_story, source: "austin_council_meetings", headline: "City Council meeting on #{date}",
                        published_at: published_at, details: { "council_date" => date })
  end

  def page = Capybara.string(response.body)

  it "lists this week's updates by department, busiest first and unnamed last" do
    follow_up("No department", austin(2026, 12, 9, 9))
    follow_up("Water plan", austin(2026, 12, 8, 9), lead_department: "Austin Water")
    homes = follow_up("Bolm Road homes", austin(2026, 12, 8, 9),
                      lead_department: "Austin Housing", item_status: "Closed")
    follow_up("Tenant rules", austin(2026, 12, 7, 9), lead_department: "Austin Housing", item_status: "Open")
    create(:news_story, section: "city_news", headline: "Library news release", published_at: austin(2026, 12, 8))

    get "/news/week"

    expect(response).to have_http_status(:ok)
    expect(page).to have_css("h1", text: "This week at City Hall")
    expect(page).to have_text("December 7 to December 13, 2026")
    expect(page.all("main h2").map(&:text)).to eq(["Housing", "Water", "Other updates"])
    expect(page).to have_link("Bolm Road homes", href: "/news/s/#{homes.id}")
    expect(page).to have_text("4 updates on Council's directives and marked 1 of them closed", normalize_ws: true)
    expect(page).to have_no_text("Library news release")
  end

  it "cuts weeks at midnight Monday in Austin" do
    follow_up("Late Sunday", austin(2026, 12, 6, 23, 59))
    follow_up("Early Monday", austin(2026, 12, 7, 0, 0))

    get "/news/week"
    expect(page).to have_text("Early Monday").and have_no_text("Late Sunday")

    get "/news/week/2026-11-30"
    expect(page).to have_text("Late Sunday").and have_no_text("Early Monday")
  end

  it "shows a meeting in the week it is held and the week its agenda is posted" do
    meeting("2026-12-10", austin(2026, 11, 25))

    %w[2026-12-07 2026-11-23].each do |week|
      get "/news/week/#{week}"
      expect(page).to have_link("City Council meeting on 2026-12-10")
    end

    get "/news/week/2026-11-30"
    expect(page).to have_no_link("City Council meeting on 2026-12-10")
  end

  it "moves between weeks, stopping at the first story and the current week" do
    follow_up("Older", austin(2026, 12, 1))

    get "/news/week"
    expect(page).to have_link("← Previous week", href: "/news/week/2026-11-30")
    expect(page).to have_no_link("Next week →")

    get "/news/week/2026-11-30"
    expect(page).to have_css("h1", text: "The week at City Hall")
    expect(page).to have_link("Next week →", href: "/news/week/2026-12-07")
    expect(page).to have_no_link("← Previous week")
  end

  it "points an empty week to the latest earlier one with stories" do
    follow_up("Older", austin(2026, 11, 18))

    get "/news/week"

    expect(page).to have_text("Nothing from City Hall yet this week")
    expect(page).to have_link("See the week of November 16", href: "/news/week/2026-11-16")
  end

  it "renders before the first sync" do
    get "/news/week"

    expect(response).to have_http_status(:ok)
    expect(page).to have_text("Nothing from City Hall yet this week").and have_no_link("← Previous week")
  end

  it "sends any day to its week's one address" do
    get "/news/week/2026-12-03"

    expect(response).to redirect_to("/news/week/2026-11-30")
  end

  it "answers not found for unreadable dates and weeks that haven't started" do
    %w[2026-13-40 nonsense 2026-12-14].each do |date|
      get "/news/week/#{date}"
      expect(response).to have_http_status(:not_found)
    end
  end

  it "is linked from the front page" do
    create(:news_story)

    get "/news"

    expect(page).to have_link("This week at City Hall →", href: "/news/week")
  end
end
