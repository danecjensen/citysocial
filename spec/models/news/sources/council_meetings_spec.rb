require "rails_helper"

RSpec.describe News::Sources::CouncilMeetings do
  let(:listing) { Rails.root.join("spec/fixtures/news/council_meetings.html").read }
  let(:meeting) { Rails.root.join("spec/fixtures/news/council_meeting_20261203.html").read }
  let(:path) { "/council/2026/20261203-reg" }

  describe ".regular_meeting_paths" do
    it "keeps regular meetings only, newest first, without duplicates" do
      expect(described_class.regular_meeting_paths(listing)).to eq(["/council/2027/20270128-reg", path])
    end

    it "raises a fetch error when the page lists no meetings at all" do
      expect { described_class.regular_meeting_paths("<html></html>") }.to raise_error(News::FetchError)
    end
  end

  describe ".parse_meeting" do
    subject(:story) { described_class.parse_meeting(meeting, path) }

    it "builds one City Hall story for the meeting" do
      expect(story).to include(
        source: "austin_council_meetings", external_id: "20261203", section: "city_hall",
        headline: "City Council meeting on December 3, 2026: what's on the agenda",
        summary: "7 items on the agenda, including 1 public hearing, 1 zoning case, and 1 policy item.",
        url: "https://www.austintexas.gov/council/2026/20261203-reg",
        topics: ["Council Meetings"]
      )
      expect(story[:details]).to include("council_date" => "2026-12-03", "agenda_count" => 7)
    end

    it "lists the notable items with a link to each one" do
      agenda = story[:details]["agenda"]

      expect(agenda.map { |item| item.values_at("number", "kind", "title") }).to eq(
        [
          [3, "money", "Authorize a contract for construction services for the South Lamar Boulevard corridor " \
                       "in the amount of $24,996,956."],
          [5, "policy", "Amending City Code Chapter 4-16 (Commercial Facilities) to regulate data center " \
                        "businesses by requiring an operator’s license."],
          [7, "hearing", "Consider an ordinance annexing approximately 2,614 acres of land in eastern Travis County."],
          [8, "zoning", "Howard Plaza: 3127 East Howard Lane"]
        ]
      )
      expect(agenda.pluck("url")).to eq(%w[003 005 007 008].map { |n| "https://www.austintexas.gov#{path}##{n}" })
      expect(agenda.pluck("amount")).to eq([24_996_956, nil, nil, nil])
    end

    it "dates the story to when the agenda was first posted, in Austin time" do
      expect(story[:published_at]).to eq(Time.find_zone("America/Chicago").local(2026, 11, 25))
    end

    it "waits until the city posts the agenda" do
      expect(described_class.parse_meeting('<div id="edims"><h2>Regular Meeting</h2></div>', path)).to be_nil
    end

    it "raises a fetch error for a page that is not a meeting" do
      expect { described_class.parse_meeting("<html>Down</html>", path) }.to raise_error(News::FetchError)
    end
  end

  describe "#fetch_stories" do
    let(:http) { double("http") }
    let(:source) { described_class.new(http: http, logger: ActiveSupport::Logger.new(nil)) }

    before { allow(http).to receive(:get).with(described_class::LISTING_URL).and_return(listing) }

    it "skips a meeting page that fails and keeps the rest" do
      allow(http).to receive(:get).with(/20270128-reg\z/).and_raise(News::FetchError, "HTTP 404")
      allow(http).to receive(:get).with(/20261203-reg\z/).and_return(meeting)

      expect(source.fetch_stories.pluck(:external_id)).to eq(["20261203"])
    end

    it "fails when no meeting page can be read, so the sync reports it" do
      allow(http).to receive(:get).with(/-reg\z/).and_raise(News::FetchError, "HTTP 503")

      expect { source.fetch_stories }.to raise_error(News::FetchError, "HTTP 503")
    end

    it "syncs without changing anything on a second run" do
      allow(http).to receive(:get).with(/-reg\z/).and_return(meeting)
      News::Sync.call(sources: [source])

      expect(News::Sync.call(sources: [source])).to have_attributes(created: 0, updated: 0, unchanged: 2)
    end
  end
end
