require "rails_helper"

RSpec.describe "My paper", type: :request do
  def page = Capybara.string(response.body)

  def headlines = page.all("article h2").map { |h| h.text.strip }

  def save_picks(**picks)
    patch "/news/mine", params: picks
    follow_redirect!
  end

  before do
    create(:news_story, headline: "Rental aid expands", topics: ["Affordable Housing"], published_at: 3.days.ago,
                        details: { "sponsor" => "Vela, Jose" })
    create(:news_story, headline: "Warehouse rules", topics: [], published_at: 1.day.ago,
                        details: { "sponsor" => "Ellis, Paige", "co_sponsors" => "Vela, Jose, Siegel, Mike" })
    create(:news_story, headline: "Trail bond update", topics: ["Parkland"], published_at: 2.days.ago, details: {})
  end

  it "shows a signed-out resident the picker until they choose something" do
    get "/news/mine"

    expect(response).to have_http_status(:ok)
    expect(page).to have_css("h1", text: "Make your own paper")
    expect(page).to have_unchecked_field("Housing").and have_unchecked_field("Jose Vela")
    expect(page).to have_css("fieldset legend", text: "Council members")
  end

  it "shows only stories matching any pick, newest first, each once and with the reason" do
    save_picks(topics: ["housing"], members: ["jose-vela"])

    expect(page).to have_css("h1", text: "My paper")
    expect(headlines).to eq(["Warehouse rules", "Rental aid expands"])
    expect(page).to have_text("In your paper for Housing and Jose Vela", count: 1)
    expect(page).to have_text("In your paper for Jose Vela", count: 1)
  end

  it "remembers picks on the next visit, ticks them for editing and relabels the front page link" do
    get "/news"
    expect(page).to have_link("Make your own paper", href: "/news/mine")

    save_picks(topics: ["parks"])
    get "/news/mine"
    expect(headlines).to eq(["Trail bond update"])

    get "/news/mine/edit"
    expect(page).to have_checked_field("Parks").and have_unchecked_field("Housing")

    get "/news"
    expect(page).to have_link("My paper", href: "/news/mine")
    expect(headlines.size).to eq(3)
  end

  it "clears the paper when everything is unticked" do
    save_picks(topics: ["parks"])
    save_picks

    expect(page).to have_css("h1", text: "Make your own paper")
    expect(page).to have_text("Your picks are cleared.")
  end

  it "explains an empty paper when nothing matches yet" do
    save_picks(topics: ["transportation"])

    expect(page).to have_text("Nothing on your picks yet")
    expect(page).to have_link("Change my picks", href: "/news/mine/edit")
  end

  it "includes a whole story section when the topic covers one" do
    create(:news_story, headline: "Crash on Riverside", topics: ["Police"], section: "public_safety",
                        source: "austin_city_news", details: {})
    save_picks(topics: ["public-safety"])

    expect(headlines).to eq(["Crash on Riverside"])
    expect(page).to have_text("In your paper for Public Safety")
  end

  it "ignores unknown picks and damaged cookies" do
    save_picks(topics: ["astrology", { "x" => "y" }], members: "nobody")
    expect(page).to have_css("h1", text: "Make your own paper")

    ["not json", "[1]", '{"topics":{"a":1},"members":5}'].each do |value|
      cookies["news_paper"] = value
      get "/news/mine"
      expect(response).to have_http_status(:ok)
      expect(page).to have_css("h1", text: "Make your own paper")
    end
  end

  it "publishes how many picks were saved, never which" do
    user = create(:user)
    post "/login", params: { email: user.email, password: "s3cret-password" }
    allow(PlatformCore::EventBus).to receive(:publish)

    patch "/news/mine", params: { topics: ["housing"], members: %w[jose-vela mike-siegel] }

    expect(PlatformCore::EventBus).to have_received(:publish)
      .with("news.paper_customized", user_id: user.id, topics_count: 1, members_count: 2)
  end
end
