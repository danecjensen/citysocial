require "rails_helper"

RSpec.describe "News front page", type: :request do
  it "shows the newest story as the lead with City Hall and Around Town sections" do
    create(:news_story, headline: "Parks partners agreements move ahead", published_at: 1.hour.ago,
                        topics: ["Parkland"])
    create(:news_story, headline: "Housing near transit memo sent", published_at: 1.day.ago)
    create(:news_story, source: "austin_city_news", section: "public_safety", headline: "Traffic fatality on Riverside",
                        published_at: 2.days.ago, details: { "source_label" => "City of Austin News" })

    get "/news"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("The Austin Paper")
    expect(response.body).to include("Parks partners agreements move ahead")
    expect(response.body).to include("City Hall").and include("Around Town")
    expect(response.body).to include("Housing near transit memo sent")
    expect(response.body).to include("Traffic fatality on Riverside")
    expect(response.body.index("Parks partners")).to be < response.body.index("Housing near transit")
  end

  it "filters by topic" do
    create(:news_story, headline: "About parks", topics: ["Parkland"])
    create(:news_story, headline: "About housing", topics: ["Housing"])

    get "/news", params: { topic: "Parkland" }

    expect(response.body).to include("About parks")
    expect(response.body).not_to include("About housing")
  end

  it "shows an empty state before the first sync" do
    get "/news"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("No stories yet")
  end

  it "shows a story page with its public facts and a link to the source" do
    story = create(:news_story, headline: "Parks partners agreements move ahead",
                                details: { "source_label" => "City of Austin Council Items Update Report",
                                           "sponsor" => "Council Member Example One",
                                           "lead_department" => "Austin Parks and Recreation" })

    get "/news/s/#{story.id}"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Council Member Example One", "Austin Parks and Recreation")
    expect(response.body).to include(%(href="#{story.url}"))
    expect(response.body).to include("Read it at the source")
  end

  it "is hidden when an admin turns the module off" do
    PlatformCore::Modules.disable!("news")

    get "/news"

    expect(response).not_to have_http_status(:ok)
  ensure
    PlatformCore::Modules.enable!("news")
  end
end
