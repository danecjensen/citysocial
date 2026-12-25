require "rails_helper"

RSpec.describe News::Sources::CityNews do
  let(:body) { Rails.root.join("spec/fixtures/news/city_news.xml").read }

  describe ".parse" do
    subject(:stories) { described_class.parse(body) }

    it "keeps every item with a real http(s) link" do
      expect(stories.pluck(:headline)).to eq([
                                               "Austin Public Health, Partners to Host HIV Testing Event",
                                               "Traffic Fatality at 4410 East Riverside Drive",
                                               "Library Hours Change for the Holidays"
                                             ])
    end

    it "files each release under a section from the city department in its link" do
      expect(stories.pluck(:section)).to eq(%w[health public_safety city_news])
      expect(stories.first[:topics]).to eq(["Health"])
      expect(stories.third[:topics]).to eq([])
    end

    it "stores a short plain-text summary, not the release body" do
      expect(stories.first[:summary])
        .to eq("Free HIV testing on Dec. 1 at the Carver Museum parking lot. Learn more at")
      expect(stories.first[:summary].length).to be <= 400
    end

    it "uses the guid as the stable id and falls back to the link" do
      expect(stories.first[:external_id]).to eq("https://www.austintexas.gov/148501")
      expect(stories.third[:external_id]).to eq("https://www.austintexas.gov/news/library-hours-change-holidays")
    end

    it "reads the feed's plain dates as Austin time" do
      expect(stories.first[:published_at]).to eq(Time.find_zone("America/Chicago").local(2026, 11, 25))
    end

    it "raises a fetch error when the body is not an RSS feed" do
      expect { described_class.parse("not xml at all") }.to raise_error(News::FetchError)
    end
  end
end
