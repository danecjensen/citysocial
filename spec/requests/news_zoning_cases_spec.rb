require "rails_helper"

RSpec.describe "News zoning cases", type: :request do
  def page = Capybara.string(response.body)

  def zoning_case(headline, district: "9", status: "In Review", **attrs)
    create(:news_story, source: "austin_zoning_cases", section: "zoning", headline: headline, topics: [],
                        details: { "kind" => "Rezoning", "council_district" => district, "case_status" => status,
                                   "address" => "4210 S Congress",
                                   "proposed_zoning" => "GR (community commercial)" }, **attrs)
  end

  it "lists cases newest first with place and status, and no other stories" do
    zoning_case("Rezoning: Older", published_at: 9.days.ago)
    zoning_case("Rezoning: Newer", status: "Approved", published_at: 1.day.ago)
    create(:news_story, headline: "Trail bond update")

    get "/news/zoning"

    expect(response).to have_http_status(:ok)
    expect(page.all("article h3").map { |h| h.text.strip }).to eq(["Rezoning: Newer", "Rezoning: Older"])
    expect(page).to have_text("4210 S Congress · District 9")
    expect(page).to have_text("Approved")
  end

  it "filters by Council district and marks the current one" do
    zoning_case("Rezoning: Ours", district: "1")
    zoning_case("Rezoning: Theirs", district: "10")

    get "/news/zoning", params: { district: "1" }

    expect(page.all("article h3").map { |h| h.text.strip }).to eq(["Rezoning: Ours"])
    expect(page).to have_css("nav[aria-label='Council districts'] a[aria-current='page']", count: 1, text: "District 1")
  end

  it "shows every district for an unknown one" do
    zoning_case("Rezoning: Ours")

    get "/news/zoning", params: { district: "99" }

    expect(page).to have_css("article h3", count: 1)
    expect(page).to have_css("a[aria-current='page']", text: "All Austin")
  end

  it "shows an empty state for a district with no cases" do
    get "/news/zoning", params: { district: "4" }

    expect(page).to have_text("No recent zoning cases in District 4")
    expect(page).to have_link("See all of Austin", href: "/news/zoning")
  end

  it "puts the newest four on the front page without displacing other news" do
    5.times { |n| zoning_case("Rezoning: Case #{n}", published_at: n.hours.ago) }
    create(:news_story, headline: "Trail bond update", published_at: 2.days.ago)

    get "/news"

    expect(page.first("article h2").text.strip).to eq("Trail bond update")
    expect(page.all("section[aria-labelledby='zoning-heading'] h3").map { |h| h.text.strip })
      .to eq((0..3).map { |n| "Rezoning: Case #{n}" })
    expect(page).to have_link("All cases by district", href: "/news/zoning")
    expect(page).to have_css("article", count: 5)
  end

  it "leaves the front page block out when there are no cases or a filter is on" do
    get "/news"
    expect(page).to have_no_text("New zoning cases")

    zoning_case("Rezoning: Ours")
    get "/news", params: { section: "city_hall" }
    expect(page).to have_no_text("New zoning cases")
  end

  it "keeps zoning cases out of the headlines other modules show" do
    zoning_case("Rezoning: Ours")
    create(:news_story, headline: "Trail bond update", published_at: 2.days.ago)

    expect(News::FrontPage.latest.map(&:headline)).to eq(["Trail bond update"])
  end

  it "shows the case facts on the story page" do
    get "/news/s/#{zoning_case('Rezoning: Ours').id}"

    expect(page).to have_css("dt", text: "Zoning requested")
    expect(page).to have_css("dd", text: "GR (community commercial)")
  end

  it "links from the Housing section" do
    get "/news/topics/housing"

    expect(page).to have_link("See zoning cases by district", href: "/news/zoning")
  end
end
