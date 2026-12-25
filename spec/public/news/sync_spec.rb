require "rails_helper"

RSpec.describe News::Sync do
  let(:council_body) { Rails.root.join("spec/fixtures/news/council_followups.json").read }
  let(:rss_body) { Rails.root.join("spec/fixtures/news/city_news.xml").read }
  let(:logger) { ActiveSupport::Logger.new(nil) }

  def fake_http(body)
    double("http").tap { |http| allow(http).to receive(:get).and_return(body) }
  end

  def sources
    [
      News::Sources::CouncilFollowups.new(http: fake_http(council_body)),
      News::Sources::CityNews.new(http: fake_http(rss_body))
    ]
  end

  it "stores stories from every source" do
    result = described_class.call(sources: sources, logger: logger)

    expect(result).to have_attributes(created: 5, updated: 0, unchanged: 0, invalid: 0)
    expect(result).to be_ok
    expect(News::Story.in_section("city_hall").count).to eq(2)
  end

  it "is idempotent: a second run changes nothing" do
    described_class.call(sources: sources, logger: logger)

    result = described_class.call(sources: sources, logger: logger)

    expect(result).to have_attributes(created: 0, updated: 0, unchanged: 5)
    expect(News::Story.count).to eq(5)
  end

  it "updates a council story in place when the city posts a new status" do
    described_class.call(sources: sources, logger: logger)
    newer = JSON.parse(council_body)
    newer.first["current_status"] = "Agreements signed with three partners."
    newer.first["current_status_updated"] = "2026-12-24T10:00:00.000"
    source = News::Sources::CouncilFollowups.new(http: fake_http(newer.to_json))

    result = described_class.call(sources: [source], logger: logger)

    story = News::Story.find_by!(external_id: "20250605-041")
    expect(result.updated).to eq(1)
    expect(story.summary).to eq("Agreements signed with three partners.")
    expect(News::Story.latest.first).to eq(story)
  end

  it "keeps going when one source fails and reports the failure" do
    broken = double("http")
    allow(broken).to receive(:get).and_raise(News::FetchError, "data.austintexas.gov answered HTTP 503")

    result = described_class.call(
      sources: [News::Sources::CouncilFollowups.new(http: broken),
                News::Sources::CityNews.new(http: fake_http(rss_body))],
      logger: logger
    )

    expect(result).not_to be_ok
    expect(result.failures).to eq([{ source: "austin_council_followups",
                                     error: "data.austintexas.gov answered HTTP 503" }])
    expect(result.created).to eq(3)
  end

  it "counts an invalid story instead of stopping the sync" do
    source = Struct.new(:key, :stories) { def fetch_stories = stories }.new(
      "test",
      [{ source: "test", external_id: "1", section: "nowhere", headline: "Bad section",
         url: "https://example.org", published_at: Time.current, topics: [], details: {} }]
    )

    result = described_class.call(sources: [source], logger: logger)

    expect(result.invalid).to eq(1)
    expect(News::Story.count).to eq(0)
  end
end
