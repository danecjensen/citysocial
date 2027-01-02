require "rails_helper"

RSpec.describe PlatformCore::Ui::CheckboxGroupComponent do
  it "renders a labelled group that submits an array and ticks the selected options" do
    render_inline(described_class.new(name: "topics", legend: "Topics", hint: "Pick any.",
                                      options: [%w[Housing housing], %w[Parks parks]], selected: ["parks"]))

    expect(page).to have_css("fieldset[aria-describedby='topics_hint'] legend", text: "Topics")
    expect(page).to have_css("#topics_hint", text: "Pick any.")
    expect(page).to have_css("input[type='checkbox'][name='topics[]']", count: 2)
    expect(page).to have_checked_field("Parks").and have_unchecked_field("Housing")
  end
end
