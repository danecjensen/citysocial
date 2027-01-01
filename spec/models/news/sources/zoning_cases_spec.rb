require "rails_helper"

RSpec.describe News::Sources::ZoningCases do
  subject(:stories) { described_class.parse(body) }

  let(:body) { Rails.root.join("spec/fixtures/news/zoning_cases.json").read }

  def parse_row(overrides)
    described_class.parse([JSON.parse(body).first.merge(overrides)].to_json).first
  end

  it "turns each request to change zoning into one story and skips other case types" do
    expect(stories.pluck(:headline)).to eq(
      ["Rezoning: 4210 S. Congress", "Rezoning: 2303 Rio Grande Street", "Historic zoning: John Henry Faulk Library",
       "Neighborhood plan change: 111 and 223 W Anderson Ln SVRD EB Multifamily"]
    )
    expect(stories).to all(include(source: "austin_zoning_cases", section: "zoning", topics: []))
  end

  it "dates a case by when it was filed, in Austin time, and links to the city's record" do
    expect(stories.first[:published_at]).to eq(Time.find_zone("America/Chicago").local(2026, 12, 4))
    expect(stories.first[:url]).to end_with("t_selected_folderrsn=13813940")
  end

  it "keeps the public facts with zoning codes explained" do
    expect(stories.first[:details]).to include(
      "case_number" => "C14-2026-0086", "case_status" => "In Review", "council_district" => "3",
      "address" => "4210 S Congress", "existing_zoning" => "CS-MU-NP (general commercial)",
      "proposed_zoning" => "CS-DBC60-NP (general commercial)"
    )
  end

  it "accepts a case that has no case number yet" do
    expect(stories.second).to include(external_id: "13821219")
    expect(stories.second[:details]).not_to have_key("case_number")
  end

  it "spells out the city's NPA shorthand" do
    expect(stories.last[:summary]).to eq("The applicant is requesting a neighborhood plan amendment.")
  end

  it "does not repeat the kind of case in the headline" do
    expect(parse_row("case_name" => "3405 Willow Springs Rezoning")[:headline]).to eq("Rezoning: 3405 Willow Springs")
  end

  it "drops missing addresses" do
    expect(parse_row("site_address" => ", ,TX")[:details]).not_to have_key("address")
  end

  it "falls back to the dataset when the link is not the city's" do
    expect(parse_row("link" => "https://example.com/x")[:url]).to eq(described_class::DATASET_URL)
    expect(parse_row("link" => nil)[:url]).to eq(described_class::DATASET_URL)
  end

  it "never asks the city for applicant or owner contact details" do
    http = class_double(News::HttpFetch, get: "[]")
    described_class.new(http: http).fetch_stories

    expect(http).to have_received(:get) do |url, params:, **|
      expect(url).to eq(described_class::ENDPOINT)
      expect(params["$select"]).not_to match(/applicant|owner|phone|people|organization|contact/)
    end
  end

  it "raises FetchError on a body that is not a list of rows" do
    expect { described_class.parse("<html>") }.to raise_error(News::FetchError)
    expect { described_class.parse('{"message":"Service unavailable"}') }.to raise_error(News::FetchError)
  end

  it "updates the same story when the case moves forward" do
    News::Story.upsert_from!(stories.first)
    expect(News::Story.upsert_from!(stories.first)).to eq(:unchanged)

    expect(News::Story.upsert_from!(parse_row("detailed_status" => "Approved"))).to eq(:updated)
    expect(News::Story.sole.details["case_status"]).to eq("Approved")
  end

  it "runs as part of the default sync" do
    expect(News::Sync.default_sources.map(&:key)).to include(described_class::KEY)
  end
end
