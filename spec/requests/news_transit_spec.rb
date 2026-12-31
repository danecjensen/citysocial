require "rails_helper"

RSpec.describe "Transit alerts in the paper", type: :request do
  it "shows a transit alert in Around Town and on the Transportation page" do
    create(:news_story, headline: "Council lead story", published_at: 1.hour.ago)
    create(:news_story, source: "capmetro_service_alerts", section: "transit", topics: %w[Transit Transportation],
                        headline: "Riverside bridge detour", published_at: 2.hours.ago,
                        url: "https://www.capmetro.org/alerts",
                        details: { "source_label" => "Capital Metro service alerts (open data)",
                                   "kind" => "Transit alert" })

    get "/news"
    expect(response.body).to include("Riverside bridge detour").and include("Transit")

    get "/news/topics/transportation"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Riverside bridge detour")
  end
end
