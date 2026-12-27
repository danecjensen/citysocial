require "rails_helper"

RSpec.describe "Today in Austin strip on the home feed", type: :request do
  let(:strip) { "section[aria-labelledby='today-in-austin-heading']" }

  before do
    post "/login", params: { email: create(:user).email, password: "s3cret-password" }
  end

  def feed_page(params = {})
    get "/feed", params: params
    expect(response).to have_http_status(:ok)
    Capybara.string(response.body)
  end

  it "shows the three newest stories, newest first, above the composer" do
    now = Time.utc(2026, 12, 26, 18)
    create(:news_story, headline: "Fourth newest", published_at: now - 3.days)
    create(:news_story, headline: "Third newest", published_at: now - 2.days)
    newest = create(:news_story, headline: "Newest", published_at: now)
    create(:news_story, headline: "Second newest", published_at: now - 1.day)

    page = feed_page

    expect(page.all("#{strip} li a").map(&:text)).to eq(["Newest", "Second newest", "Third newest"])
    expect(page).to have_css("#{strip} a[href='/news/s/#{newest.id}']", text: "Newest")
    expect(page).to have_css("#{strip} time[datetime='2026-12-26']", text: "Dec 26, 2026")
    expect(page).to have_css("#{strip} a[href='/news']", text: "Read the Austin Paper")
    expect(response.body.index("Today in Austin")).to be < response.body.index("Share with your city")
  end

  it "shows nothing before the first sync" do
    expect(feed_page).to have_no_text("Today in Austin")
  end

  it "stays out of the saved posts view" do
    create(:news_story)

    expect(feed_page(filter: "saved")).to have_no_text("Today in Austin")
  end

  it "disappears when an admin turns the news module off" do
    create(:news_story)
    PlatformCore::Modules.disable!("news")

    expect(feed_page).to have_no_text("Today in Austin")
  ensure
    PlatformCore::Modules.enable!("news")
  end
end
