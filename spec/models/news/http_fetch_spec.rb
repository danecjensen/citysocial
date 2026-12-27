require "rails_helper"

RSpec.describe News::HttpFetch do
  it "refuses plain http so sources are always fetched over TLS" do
    expect { described_class.get("http://www.austintexas.gov/site/news/rss.xml") }
      .to raise_error(News::FetchError, /non-https/)
  end
end
