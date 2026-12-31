require "rails_helper"

RSpec.describe News::Sources::TransitAlerts do
  let(:body) { Rails.root.join("spec/fixtures/news/transit_alerts.json").read }
  let(:now) { Time.zone.at(1_798_675_200) }

  describe ".parse" do
    subject(:stories) { described_class.parse(body, now: now) }

    it "keeps current alerts with a headline and skips expired, headerless and non-alert entities" do
      expect(stories.pluck(:external_id)).to eq(%w[alert-riverside-detour alert-holiday])
      expect(stories).to all(include(source: "capmetro_service_alerts", section: "transit"))
    end

    it "reads camelCase and snake_case feeds and prefers the English translation" do
      expect(stories.pluck(:headline))
        .to eq(["Riverside and I-35 bridge construction detour", "Holiday service schedule"])
    end

    it "stores a short plain-text summary with bare links removed" do
      expect(stories.first[:summary]).to eq("Routes 20 and 7 detour around the bridge work. Details at")
      expect(stories.second[:summary]).to be_nil
    end

    it "links only to capmetro.org over https and falls back to the alerts page" do
      expect(stories.first[:url]).to eq("https://www.capmetro.org/alerts/riverside-and-ih-35-bridge-construction-detour")
      expect(stories.second[:url]).to eq("https://www.capmetro.org/alerts")
    end

    it "dates each story from the start of its active period" do
      expect(stories.first[:published_at]).to eq(Time.zone.at(1_798_588_800))
      expect(stories.second[:published_at]).to eq(Time.zone.at(1_798_675_200))
    end

    it "tags stories for the Transportation section and keeps cause and effect" do
      expect(stories.first[:topics]).to eq(%w[Transit Transportation])
      expect(stories.first[:details]).to include("effect" => "Detour", "cause" => "Construction")
    end

    it "raises a fetch error for a body that is not a GTFS-Realtime feed" do
      expect { described_class.parse("<html>") }.to raise_error(News::FetchError)
      expect { described_class.parse("[]") }.to raise_error(News::FetchError)
      expect { described_class.parse('{"header":{}}') }.to raise_error(News::FetchError)
    end
  end

  describe "#fetch_stories" do
    it "reads the open data file" do
      http = double("http")
      expect(http).to receive(:get).with(described_class::ENDPOINT).and_return(body)

      expect(described_class.new(http: http).fetch_stories.size).to eq(2)
    end
  end
end
