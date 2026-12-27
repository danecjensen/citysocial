require "rails_helper"

RSpec.describe News::FrontPage do
  it "returns the newest headlines as plain values with their story paths" do
    older = create(:news_story, headline: "Older", published_at: 2.days.ago)
    newer = create(:news_story, headline: "Newer", published_at: 1.hour.ago)

    headlines = described_class.latest(limit: 2)

    expect(headlines.map(&:headline)).to eq(%w[Newer Older])
    expect(headlines.first.path).to eq("/news/s/#{newer.id}")
    expect(headlines.first.section).to eq("City Hall")
    expect(headlines.last.path).to eq("/news/s/#{older.id}")
  end
end
