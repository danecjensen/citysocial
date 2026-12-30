require "rails_helper"

RSpec.describe "News topic sections", type: :request do
  def page = Capybara.string(response.body)

  it "lists a section's stories newest first, from council tags and city departments" do
    create(:news_story, headline: "Trail bond update", topics: ["Parkland"], published_at: 2.days.ago)
    create(:news_story, headline: "Pool season dates", topics: ["Parks"], section: "city_news",
                        source: "austin_city_news", published_at: 1.day.ago)
    create(:news_story, headline: "Rezoning on Burnet", topics: ["Zoning"])

    get "/news/topics/parks"

    expect(response).to have_http_status(:ok)
    expect(page).to have_css("h1", text: "Parks")
    expect(page.all("article h2").map { |h| h.text.strip }).to eq(["Pool season dates", "Trail bond update"])
  end

  it "groups the council's affordable housing and zoning tags under Housing" do
    create(:news_story, headline: "Rental aid expands", topics: ["Affordable Housing"])
    create(:news_story, headline: "Rezoning on Burnet", topics: %w[Culture Zoning])

    get "/news/topics/housing"

    expect(response.body).to include("Rental aid expands", "Rezoning on Burnet")
  end

  it "includes tagged council items and every public safety release under Public Safety" do
    create(:news_story, headline: "Council reviews 911 staffing", topics: ["Public Safety"])
    create(:news_story, headline: "Traffic fatality on Riverside", topics: ["Police"], section: "public_safety",
                        source: "austin_city_news")
    create(:news_story, headline: "Library hours change", topics: [], section: "city_news")

    get "/news/topics/public-safety"

    expect(response.body).to include("Council reviews 911 staffing", "Traffic fatality on Riverside")
    expect(response.body).not_to include("Library hours change")
  end

  it "links every section from the front page and marks the current one" do
    get "/news"
    hrefs = page.all("nav[aria-label='Sections'] a").pluck(:href)
    expect(hrefs).to eq(%w[/news/topics/housing /news/topics/transportation /news/topics/parks
                           /news/topics/public-safety])

    get "/news/topics/transportation"
    expect(page).to have_css("nav[aria-label='Sections'] a[aria-current='page']", count: 1, text: "Transportation")
  end

  it "shows an empty state with a way back when a section has no stories" do
    create(:news_story, topics: ["Housing"])

    get "/news/topics/transportation"

    expect(response).to have_http_status(:ok)
    expect(page).to have_text("No Transportation stories yet")
    expect(page).to have_link("Read all stories")
  end

  it "answers 404 for an unknown section" do
    get "/news/topics/astrology"

    expect(response).to have_http_status(:not_found)
  end
end
