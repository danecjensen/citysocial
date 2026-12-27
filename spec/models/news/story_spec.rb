require "rails_helper"

RSpec.describe News::Story do
  it "rejects links that are not http(s)" do
    story = build(:news_story, url: "javascript:alert(1)")

    expect(story).not_to be_valid
    expect(story.errors[:url]).to be_present
  end

  it "keeps one story per source and external id" do
    create(:news_story, external_id: "same")

    expect(build(:news_story, external_id: "same")).not_to be_valid
    expect(build(:news_story, external_id: "same", source: "austin_city_news")).to be_valid
  end

  it "finds stories by topic and lists topics by use" do
    create(:news_story, topics: %w[Housing Parkland])
    create(:news_story, topics: %w[Housing])

    expect(described_class.tagged("Parkland").count).to eq(1)
    expect(described_class.top_topics).to eq(%w[Housing Parkland])
  end
end
