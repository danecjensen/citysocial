require "rails_helper"

RSpec.describe "News Council meetings", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  def create_meeting(date, agenda: [])
    create(:news_story, source: "austin_council_meetings", external_id: date.delete("-"),
                        headline: "City Council meeting on #{date}", topics: ["Council Meetings"],
                        published_at: Time.zone.parse(date) - 6.days,
                        details: { "council_date" => date, "agenda_count" => 5, "agenda" => agenda })
  end

  def agenda
    [{ "number" => 3, "kind" => "money", "title" => "Authorize a corridor contract", "amount" => 24_996_956,
       "url" => "https://www.austintexas.gov/council/2027/20270128-reg#003" },
     { "number" => 7, "kind" => "hearing", "title" => "Consider an annexation",
       "url" => "https://www.austintexas.gov/council/2027/20270128-reg#007" }]
  end

  before { travel_to Time.find_zone("America/Chicago").local(2027, 1, 25, 21) }

  it "groups the agenda by kind, links each item and counts the rest" do
    get "/news/s/#{create_meeting('2027-01-28', agenda: agenda).id}"

    page = Capybara.string(response.body)
    expect(page).to have_css("section h2", text: "Public hearings")
    expect(page).to have_css("section h2", text: "$10 million or more")
    expect(page).to have_no_css("h2", text: "Zoning cases")
    expect(page).to have_link("Consider an annexation", href: agenda.last["url"])
    expect(page).to have_text("Item 3 · names $24,996,956")
    expect(page).to have_text("Plus 3 more items")
    expect(page).to have_link("How to speak at a Council meeting")
    expect(page.text.index("Public hearings")).to be < page.text.index("$10 million or more")
  end

  it "says so once the meeting is over, but not on the day itself" do
    story = create_meeting("2027-01-28", agenda: agenda)

    travel_to Time.find_zone("America/Chicago").local(2027, 1, 28, 22)
    get "/news/s/#{story.id}"
    expect(response.body).not_to include("already happened")

    travel_to Time.find_zone("America/Chicago").local(2027, 1, 29, 0, 1)
    get "/news/s/#{story.id}"
    expect(response.body).to include("already happened")
    expect(response.body).not_to include("How to speak at a Council meeting")
  end

  it "points to the soonest upcoming meeting on the front page" do
    create_meeting("2026-12-03")
    soonest = create_meeting("2027-01-28")
    create_meeting("2027-02-11")
    create(:news_story, headline: "Newest update", published_at: Time.current)

    get "/news"

    page = Capybara.string(response.body)
    expect(page).to have_css("h2", text: "Next Council meeting")
    expect(page).to have_link("Thursday, January 28", href: "/news/s/#{soonest.id}")
  end

  it "leaves the callout off when no meeting is coming up or the page is filtered" do
    create_meeting("2026-12-03")
    get "/news"
    expect(response.body).not_to include("Next Council meeting")

    create_meeting("2027-01-28")
    create(:news_story, headline: "Newest update", topics: ["Housing"])
    get "/news", params: { topic: "Housing" }
    expect(response.body).not_to include("Next Council meeting")
  end

  it "shows no agenda on an ordinary story" do
    get "/news/s/#{create(:news_story).id}"

    expect(response.body).not_to include("already happened", "full agenda")
  end
end
