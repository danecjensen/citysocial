require "rails_helper"

RSpec.describe News::CouncilMember do
  def member(source_name) = described_class.new(source_name: source_name)

  it "splits the city's run-together list of names" do
    names = described_class.parse("Vela, Jose, Harper-Madison, Natasha").map(&:name)

    expect(names).to eq(["Jose Vela", "Natasha Harper-Madison"])
    expect(described_class.parse(nil)).to eq([])
    expect(described_class.parse("Mayor")).to eq([])
  end

  it "lists everyone named on a story once, by last name" do
    create(:news_story, details: { "sponsor" => "Vela, Jose", "co_sponsors" => "Alter, Ryan, Siegel, Mike" })
    create(:news_story, details: { "sponsor" => "Siegel, Mike" })
    create(:news_story, details: {})

    expect(described_class.all.map(&:slug)).to eq(%w[ryan-alter mike-siegel jose-vela])
  end

  it "finds stories a member sponsored or co-sponsored, without mixing up similar names" do
    sponsored = create(:news_story, details: { "sponsor" => "Vela, Jose" })
    co_sponsored = create(:news_story, details: { "sponsor" => "Ellis, Paige",
                                                  "co_sponsors" => "Alter, Ryan, Vela, Jose, Siegel, Mike" })
    create(:news_story, details: { "sponsor" => "Velasquez, Jose", "co_sponsors" => "Alter, Alison" })

    expect(member("Vela, Jose").stories).to contain_exactly(sponsored, co_sponsored)
    expect(member("Alter, Ryan").stories).to contain_exactly(co_sponsored)
  end
end
