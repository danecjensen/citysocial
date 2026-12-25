require "rails_helper"

RSpec.describe News::Sources::CouncilFollowups do
  let(:body) { Rails.root.join("spec/fixtures/news/council_followups.json").read }

  describe ".parse" do
    subject(:stories) { described_class.parse(body) }

    it "turns each council item into one City Hall story and skips rows without a request number" do
      expect(stories.size).to eq(2)
      expect(stories.pluck(:external_id)).to eq(%w[20250605-041 20240903-044])
      expect(stories).to all(include(source: "austin_council_followups", section: "city_hall"))
    end

    it "writes a plain-text headline without the legal preamble" do
      expect(stories.first[:headline]).to eq(
        "Directing the City Manager to work with parks nonprofit partners on partnership agreements " \
        "for parkland stewardship."
      )
      expect(stories.second[:headline]).to start_with("Amending City Code Title 25")
    end

    it "keeps a short status summary with bare tracking links removed" do
      summary = stories.first[:summary]
      expect(summary).to include("drafting agreements with the Law Department")
      expect(summary).not_to include("http")
      expect(summary.length).to be <= 600
    end

    it "links to the council item over https and reads update times as Austin time" do
      expect(stories.first[:url]).to eq("https://www.austintexas.gov/department/city-council/2025/20250605-reg.htm#041")
      expect(stories.first[:published_at]).to eq(Time.find_zone("America/Chicago").local(2026, 12, 20, 18, 29, 16))
    end

    it "splits tags on commas or semicolons into topics" do
      expect(stories.first[:topics]).to eq(%w[Parkland Equity])
      expect(stories.second[:topics]).to eq(%w[Housing Transportation])
    end

    it "keeps the public facts for the story page" do
      expect(stories.first[:details]).to include(
        "sponsor" => "Council Member Example One",
        "lead_department" => "Austin Parks and Recreation",
        "council_date" => "2025-06-05",
        "request_type" => "Resolution"
      )
    end

    it "raises a fetch error for a body that is not a JSON array" do
      expect { described_class.parse("<html>") }.to raise_error(News::FetchError)
      expect { described_class.parse('{"error":true}') }.to raise_error(News::FetchError)
    end
  end

  describe "#fetch_stories" do
    it "asks the open data API for the newest updates" do
      http = double("http")
      expect(http).to receive(:get).with(
        described_class::ENDPOINT,
        params: hash_including("$order" => "current_status_updated DESC"),
        headers: {}
      ).and_return(body)

      expect(described_class.new(http: http).fetch_stories.size).to eq(2)
    end
  end
end
