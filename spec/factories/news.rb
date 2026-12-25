FactoryBot.define do
  factory :news_story, class: "News::Story" do
    source { "austin_council_followups" }
    sequence(:external_id) { |n| "2026-#{n}" }
    section { "city_hall" }
    sequence(:headline) { |n| "Council directive #{n} gets an update" }
    summary { "The department posted a status note." }
    url { "https://www.austintexas.gov/council/2026/20261203-reg#001" }
    published_at { Time.current }
    topics { ["Housing"] }
    details { { "source_label" => "City of Austin Council Items Update Report", "kind" => "Council follow-up" } }
  end
end
